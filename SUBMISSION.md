# Submission — Strengthen Redmine API Authentication

TaxDome technical challenge. A defensible slice of [Redmine #43881](https://www.redmine.org/issues/43881):
the **required core, API rate limiting**, shipped end to end on a branch off tag **6.1.2**.

A caller that exceeds its allowed API request rate gets **HTTP 429**.

## The three deliverables

### 1. Git repository
- Branch **`feature/api-rate-limiting`**, six commits on top of tag `6.1.2`.
- Clone → install → migrate → verify: see **[README.md](README.md) → "How to run & verify"**.
- The slice itself: `lib/redmine/api_rate_limiter.rb`, a `before_action` in
  `app/controllers/application_controller.rb`, config in
  `config/configuration.yml.example`, an i18n key, and tests under
  `test/unit/lib/redmine/` and `test/integration/api_test/`.

### 2. AI workflow artifacts — see [`docs/ai-workflow/`](docs/ai-workflow/)
- **Tool:** Claude Code (Claude Opus 4.8) — sole tool, one continuous session.
- **Workflow:** `/grill-with-docs` (design interrogation → [`CONTEXT.md`](CONTEXT.md))
  → `/to-issues` (vertical slices → [`docs/ai-workflow/issues/`](docs/ai-workflow/issues/))
  → `/tdd` (red-green implementation) → `/code-review` + fixes.
- **Transcript:** [`docs/ai-workflow/session-transcript.md`](docs/ai-workflow/session-transcript.md) (cleaned full session).
- **Commit history:** one focused commit per slice (`git log 6.1.2..HEAD`).

### 3. README — see [README.md](README.md)
Approach, what's done / deferred, assumptions, run + verify steps, and — for the
rate-limiting core — how it works, the algorithm trade-off, and the limits of
the approach.

## Quick verify

```sh
# Ruby 3.3.x, RubyGems ~> 3.6 (gem update --system 3.6.9 if needed), Bundler 2.x
bundle install
# create config/database.yml per README, then:
bin/rails db:create db:migrate
RAILS_ENV=test bin/rails db:create db:migrate
bin/rails test test/unit/lib/redmine/api_rate_limiter_test.rb \
               test/integration/api_test/rate_limiting_test.rb
# => 13 runs, 31 assertions, 0 failures
```

Verified states at submission: slice tests **13/0 failures**; full `test/integration/api_test/`
suite **365/0 failures** (existing API tests unaffected); a representative HTML
controller suite **475/0 failures**.

## Notes
- `config/database.yml` (SQLite) and `Gemfile.lock` are gitignored, per Redmine
  convention — the README gives the exact SQLite `database.yml` to drop in.
- Deferred pillars (tokens/scopes, audit logging, endpoint control, CORS) and
  why, are listed in the README; notably Redmine 6.1 already ships Doorkeeper
  OAuth2 with scopes.
