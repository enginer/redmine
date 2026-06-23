# 04 — README + AI workflow artifacts

**Type:** HITL
**Covers:** Deliverables 2 (AI workflow artifacts) and 3 (README)

## Parent

- TaxDome Technical Challenge — "Strengthen Redmine API Authentication"

## What to build

The narrative deliverables that make the slice defensible. HITL because it is the candidate's voice and requires curating the AI-session artifacts.

**README** covering:

- Approach and what's done / what's deferred / assumptions made
- How to clone, install, run migrations, run the app, and verify the slice
- **How rate limiting works and the limits of the approach** (required by the rubric): fixed-window mechanism; the known boundary-burst weakness; the single-process memory-store caveat and the swappable seam to a shared store (memcached/Redis — matching Redmine's commented `mem_cache_store`)
- A short comparison table — fixed window vs sliding-window-counter vs token-bucket — and a named **upgrade path** for production
- Why a hand-rolled throttle over `rack-attack` (Redmine adds no such dependency; rack-attack noted as the production path / alternative considered)
- Note that Redmine 6.1 already ships Doorkeeper OAuth2 with scopes, so the ticket's token/scope pillars are partly covered upstream and deliberately deferred

**AI workflow artifacts:**

- Exported transcripts of the grilling/design session and the implementation session
- Tool named (Claude Code) and how it fit the workflow
- Clean, readable commit history that tells the story

## Acceptance criteria

- [ ] README covers approach, done, deferred, assumptions, and run+verify steps
- [ ] README states how rate limiting works and its limits, with the algorithm comparison and upgrade path
- [ ] README justifies the hand-rolled-vs-rack-attack and storage-backend choices
- [ ] AI session transcripts are exported and included; the tool (Claude Code) is named
- [ ] Commit history is clean and tells a coherent story
- [ ] A fresh clone can be verified end-to-end by following the README alone

## Blocked by

- 01 — Core rate limiter → HTTP 429
- 02 — Externalize limits to configuration.yml
- 03 — Differentiated auth/anon limits + headers + i18n
