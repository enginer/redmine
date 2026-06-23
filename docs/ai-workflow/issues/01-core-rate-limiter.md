# 01 — Core rate limiter → HTTP 429 (tracer bullet)

**Type:** AFK
**Covers:** Required core (Redmine #43881, pillar 3 — API rate limiting)

## Parent

- TaxDome Technical Challenge — "Strengthen Redmine API Authentication"
- Upstream ticket: Redmine #43881 (pillar 3 — rate limiting)

## What to build

The thinnest end-to-end path that produces an HTTP 429 for an over-limit **Caller** making **API requests**.

A request that exceeds a fixed per-minute cap receives `429 Too Many Requests`; requests under the cap pass through unchanged. Behaviour:

- A self-contained fixed-window counter (calendar-aligned bucket, key = `caller:floor(now/window)`, TTL = window) backed by a **dedicated in-process memory store owned by the limiter** — deliberately not `Rails.cache`, because Redmine's dev env uses `:null_store` and would silently never count.
- The limiter is invoked from a thin controller hook that runs only for **API requests** (reuse Redmine's existing `api_request?`) and only after the current user is resolved (after `user_setup`, so `User.current` is available).
- **Caller** identity resolves in priority order: authenticated `User.current` → API key from request → client IP (per `CONTEXT.md`).
- Over-limit response is rendered through Redmine's existing `render_error` (format-aware xml/json body) with status `429` and a `Retry-After` header.
- Counter increments atomically (`store.increment`), no read-modify-write race.
- Limit/window are sane hardcoded constants for now (e.g. 60/min) — externalized in issue 02.

Layer cut: controller hook → limiter unit → memory store → HTTP 429 → tests.

## Acceptance criteria

- [ ] An API request (`.json`/`.xml`) exceeding the cap returns `429`; the body is in the request's format (via `render_error`)
- [ ] The `429` response carries a `Retry-After` header
- [ ] Requests under the cap are unaffected; the HTML UI is never rate-limited
- [ ] Caller keying works: same API key/user shares one bucket; distinct callers have independent buckets; anonymous falls back to IP
- [ ] Unit test for the limiter class covers increment, remaining, over-limit block, and window reset (time advanced via `travel_to`, no `sleep`); store is reset between tests
- [ ] Integration test under `test/integration/api_test/` asserts `assert_response :too_many_requests` on over-limit
- [ ] `test/integration/api_test/` suite stays green

## Blocked by

- None — can start immediately
