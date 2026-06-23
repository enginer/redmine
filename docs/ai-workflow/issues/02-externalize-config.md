# 02 — Externalize limits to configuration.yml + OFF-in-test

**Type:** AFK
**Covers:** Operability; protecting Redmine's existing test suite

## Parent

- TaxDome Technical Challenge — "Strengthen Redmine API Authentication"

## What to build

Move the hardcoded limit/window/enabled flag out of code into Redmine's file-based operational config (`Redmine::Configuration`, read from `config/configuration.yml`) — the same mechanism Redmine uses for `sudo_mode_timeout`, `thumbnails_generation_timeout`, etc. Rate limiting is an operational knob, not a per-user business Setting, so it belongs here rather than in the admin Settings UI.

Behaviour:

- A master `enabled` flag plus the per-minute limit and window are read from configuration, with the code-level defaults as fallback.
- **Default OFF in the `test` environment** so Redmine's existing API tests (which fire many requests) are not throttled and do not fail spuriously. Enabled by default in development/production.
- The slice's own tests explicitly enable the limiter with a tiny limit to exercise it.
- Document the keys in `config/configuration.yml.example`.

## Acceptance criteria

- [ ] Limit, window, and enabled flag are read from `Redmine::Configuration` with safe defaults when unset
- [ ] Rate limiting is disabled by default under the `test` environment
- [ ] A test confirms that when disabled, no request ever receives `429`
- [ ] The slice's functional/integration tests enable the limiter explicitly with a low limit
- [ ] `config/configuration.yml.example` documents the new keys with their defaults
- [ ] Full existing test suite is unaffected by the limiter (no spurious 429s)

## Blocked by

- 01 — Core rate limiter → HTTP 429
