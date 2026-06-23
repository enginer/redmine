# Redmine API Rate Limiting — TaxDome Technical Challenge

A defensible slice of [Redmine #43881](https://www.redmine.org/issues/43881)
("Strengthen API authentication"), branched off tag **6.1.2**.

The ticket lists six pillars (tokens, scopes, **rate limiting**, audit logging,
endpoint control, CORS). This slice ships the **required core — rate limiting**
— end to end, and deliberately defers the rest (see [Deferred](#whats-deferred)).

---

## TL;DR — what's done

A caller that exceeds its allowed API request rate gets **HTTP 429**.

- **Fixed-window** counter, **per-Caller** (authenticated `User` → client IP).
- **Differentiated limits**: authenticated callers get a higher limit than
  anonymous (IP-keyed) ones.
- Every API response carries **`X-RateLimit-Limit` / `-Remaining` / `-Reset`**;
  a 429 also carries **`Retry-After`** and a **localized** error body.
- **Config-driven** via `config/configuration.yml`; **off in the test
  environment by default** so the existing suite is never throttled.
- Covered by **unit + integration tests** (`travel_to`, no `sleep`).

Only HTML-free API requests (`.json` / `.xml`) are throttled — never the web UI.

---

## How to run & verify

### Prerequisites

- **Ruby 3.3.x** with **RubyGems `~> 3.6`** and **Bundler 2.x**.
  > Some very recent Ruby builds ship RubyGems 4, which a few of Redmine's gems
  > (e.g. `commonmarker`) don't yet support. If `bundle install` fails on
  > version resolution, run `gem update --system 3.6.9`.
- SQLite 3 (used here for zero-setup; swap the adapter for MySQL/PostgreSQL in
  production).

### Install & migrate

```sh
# 1. Database config (SQLite, gitignored — create it locally):
cat > config/database.yml <<'YAML'
default: &default
  adapter: sqlite3
  pool: 5
  timeout: 5000
development:
  <<: *default
  database: db/redmine_development.sqlite3
test:
  <<: *default
  database: db/redmine_test.sqlite3
YAML

# 2. Install gems and build the DB:
bundle install
bin/rails db:create db:migrate
RAILS_ENV=test bin/rails db:create db:migrate
```

### Verify with tests (fastest)

```sh
bin/rails test test/unit/lib/redmine/api_rate_limiter_test.rb \
               test/integration/api_test/rate_limiting_test.rb
# 11 runs, 25 assertions, 0 failures

# The existing API suite still passes — nothing was broken:
bin/rails test test/integration/api_test/
```

### Verify manually against a running server

Rate limiting is **off in `test` only**; in development it is on. Set a tiny
limit so you can trip it by hand, in `config/configuration.yml`:

```yaml
default:
  api_rate_limit_enabled: true
  api_rate_limit_per_minute: 3
```

Then, with a user's API key (My account → API access key):

```sh
for i in $(seq 1 5); do
  curl -s -o /dev/null -w "%{http_code} " \
    -H "X-Redmine-API-Key: YOUR_KEY" http://localhost:3000/users/current.json
done
# => 200 200 200 429 429
```

---

## How the rate limiting works

1. **Where it hooks.** A `before_action :rate_limit_api` in
   `ApplicationController`, placed right after `:user_setup` (so the Caller
   identity is already resolved) and **before** `:check_if_login_required` (so
   even requests that will be denied still count — limiting API-key brute
   force). It no-ops unless `api_request?` is true, reusing Redmine's own
   helper, so the HTML UI is untouched.

2. **Who the Caller is.** `User.current` if authenticated (covers API key,
   OAuth, and HTTP Basic — all resolved upstream by `find_current_user`),
   otherwise the client IP.

3. **Counting.** `Redmine::ApiRateLimiter` keeps a counter per
   `"<caller>:<window_start>"` in a cache store, where `window_start` is the
   wall-clock minute floored. Each window uses a fresh key, so the count resets
   implicitly. Incrementing is atomic (`store.increment`).

4. **The response.** Under the limit: the request proceeds, with
   `X-RateLimit-*` headers attached. Over the limit: a `429` with `Retry-After`
   and a localized body rendered through Redmine's `common/error_messages`
   template (same shape as a validation error, in the request's format).

### Algorithm choice & the limits of this approach

I chose a **fixed window** — the simplest correct option, with the smallest bug
surface for a focused slice and atomic counting for free.

| Algorithm | Pros | Cons |
|---|---|---|
| **Fixed window** *(chosen)* | Minimal code; atomic `increment`; exact `Reset` | **Boundary burst**: up to 2× the limit across a window edge |
| Sliding-window counter | Smooths the boundary burst | Two windows + weighting; fuzzier `Reset` |
| Token bucket | Controlled bursts | More state (tokens + timestamp); trickier atomic refill |

**Known limits — and the production upgrade path:**

- **Boundary burst.** A caller can send up to `limit` at the end of one window
  and `limit` again at the start of the next. Upgrade to a **sliding-window
  counter** (closest in complexity) if that matters.
- **Single-process counters.** The default store is an in-process
  `MemoryStore`, so with N web workers the effective limit is ~N×. The store is
  a deliberate **swappable seam** — point it at a shared **Redis/Memcached**
  (matching the `mem_cache_store` line Redmine already ships commented in
  `production.rb`) for a cluster.
- **IP keying for anonymous callers.** Callers behind the same NAT/proxy share
  a bucket, and IPs are spoofable — hence the *tighter* anonymous limit.
- **Layer.** Running inside Rails (not as Rack middleware) means it doesn't stop
  floods before routing. A Rack-level limiter (e.g. `rack-attack`) would catch
  earlier, pre-auth abuse — see below.

### Why hand-rolled, not `rack-attack`

`rack-attack` is the ecosystem standard and would be my recommendation for a
production rollout. For *this* slice I wrote a small class instead because:

- Redmine deliberately carries **no such dependency** and implements its
  infrastructure (2FA, OAuth) in-tree; adding a runtime gem the maintainers
  haven't accepted is their call (the ticket is still awaiting guidance).
- The interesting logic — keying on the authenticated Caller and limiting only
  API requests — is custom either way; the gem would mostly save the ~40-line
  counter.

`rack-attack` is noted here as the considered alternative / production path.

### Why this storage backend

A **dedicated `MemoryStore` owned by the limiter**, not `Rails.cache` — Redmine's
development environment uses `:null_store`, so a `Rails.cache`-based limiter
would *silently never count* on a fresh clone. The store is injectable, so
production can supply a shared backend without touching the limiter.

---

## Configuration

In `config/configuration.yml` (documented in `configuration.yml.example`):

| Key | Default | Meaning |
|---|---|---|
| `api_rate_limit_enabled` | on (off in `test`) | Master switch |
| `api_rate_limit_per_minute` | `60` | Limit for an authenticated Caller |
| `api_rate_limit_anonymous_per_minute` | `30` | Limit for an anonymous (IP) Caller |

---

## What's deferred

| Pillar | Why deferred |
|---|---|
| Personal access tokens + **scopes** | Redmine 6.1 **already ships Doorkeeper OAuth2 with scopes** (`access_token.scopes` → `user.oauth_scope`); largely covered upstream. |
| Audit logging, endpoint control, CORS | Out of scope for a focused rate-limiting slice. |
| Admin-UI `Setting` for the limits | Used file-based `Redmine::Configuration` instead — rate limits are operational config, not a per-user business setting. A UI toggle is the fuller integration. |

---

## Assumptions

- SQLite is acceptable for review; production would use MySQL/PostgreSQL.
- A one-minute window ("per minute") is a sensible default unit.
- Throttling only `.json`/`.xml` requests is the right reading of "API rate
  limiting"; atom feeds and the HTML UI are out of scope.

---

## Tests

- **Unit** (`test/unit/lib/redmine/api_rate_limiter_test.rb`): limit
  enforcement, independent per-Caller buckets, window reset, config fallbacks —
  time advanced with `travel_to`, never `sleep`.
- **Integration** (`test/integration/api_test/rate_limiting_test.rb`): the
  full HTTP contract — under-limit OK, over-limit 429 + `Retry-After`,
  `X-RateLimit-*` headers, auth/anon differentiation, disabled → never 429,
  localized 429 body.
- Off-in-test keeps the **existing 360+ API tests green**.

---

## AI workflow

Built with **Claude Code** (Claude Opus 4.8). The work ran as three chained
skills, each leaving an artifact:

1. **`grill-with-docs`** — an adversarial design interview that interrogated
   every decision against the real 6.1.2 code (cache store, auth flow, error
   rendering, test conventions) before any code was written. Output: the domain
   glossary in [`CONTEXT.md`](CONTEXT.md).
2. **`to-issues`** — broke the plan into four vertical-slice issues (tracer
   bullets), saved under [`docs/ai-workflow/issues/`](docs/ai-workflow/issues/).
3. **`tdd`** — red-green-refactor, one test at a time, against a live test DB.

The **commit history** tells the story slice by slice; see
[`docs/ai-workflow/`](docs/ai-workflow/) for the workflow writeup and the
session transcript.
