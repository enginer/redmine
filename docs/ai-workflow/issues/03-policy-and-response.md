# 03 — Differentiated auth/anon limits + X-RateLimit headers + i18n

**Type:** AFK
**Covers:** Threat-model awareness; complete HTTP rate-limit semantics

## Parent

- TaxDome Technical Challenge — "Strengthen Redmine API Authentication"

## What to build

Raise the slice from "returns 429" to a production-shaped rate-limit response.

Behaviour:

- **Differentiated limits by Caller trust:** an authenticated Caller gets the higher limit; an anonymous (IP-keyed) Caller gets a tighter one — IPs are shared and spoofable, so they are treated as less trusted. Both limits are configurable (extends issue 02).
- **Full rate-limit headers** on every API response (not only on 429): `X-RateLimit-Limit`, `X-RateLimit-Remaining`, `X-RateLimit-Reset` (epoch of the next window boundary), alongside `Retry-After` on the 429.
- **Localized message:** the 429 body message comes from an i18n key (`error_api_rate_limit_exceeded`) added to `config/locales/en.yml`, consistent with how Redmine renders all other API errors.

## Acceptance criteria

- [ ] Authenticated and anonymous Callers have separate, configurable limits; anonymous is tighter
- [ ] `X-RateLimit-Limit`, `X-RateLimit-Remaining`, and `X-RateLimit-Reset` are present on API responses and accurate
- [ ] `X-RateLimit-Reset` reflects the next calendar-aligned window boundary
- [ ] The 429 message is served from the `error_api_rate_limit_exceeded` locale key
- [ ] Tests assert the differentiated limits and the presence/correctness of the headers
- [ ] Headers and message render correctly in both json and xml formats

## Blocked by

- 01 — Core rate limiter → HTTP 429
- 02 — Externalize limits to configuration.yml (limits are config-driven)
