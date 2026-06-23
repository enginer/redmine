# AI workflow artifacts

This slice was built **AI-first** with **Claude Code** (model: Claude Opus 4.8).
The point of this folder is to *show the work* — how the problem was scoped,
sliced, and implemented with AI in the loop.

## Tooling

| Tool | Role |
|---|---|
| **Claude Code** (Opus 4.8) | The whole session — design interrogation, planning, and TDD implementation, driving the local Redmine checkout, tests, and git. |

No other assistants were used. Everything below was produced in a single
continuous session.

## The workflow — three chained skills

The session ran as three deliberate phases, each leaving a durable artifact:

### 1. Design interrogation — `grill-with-docs`

Before writing any code, the plan was stress-tested question-by-question
against the **real Redmine 6.1.2 source**, not assumptions. Each decision was
grounded in something found in the codebase:

- cache stores (`production.rb` ships `mem_cache_store` commented; dev uses
  `:null_store` — which drove the *dedicated store* decision),
- the API auth flow (`user_setup` → `find_current_user`, `api_request?`,
  `api_key_from_request`) — which fixed *where* the hook goes and *how* the
  Caller is keyed,
- error rendering (`render_error`, `render_api_errors`) and the minitest
  conventions (`Redmine::ApiTest::Base`).

**Artifact:** the domain glossary in [`../../CONTEXT.md`](../../CONTEXT.md).

### 2. Slicing — `to-issues`

The plan was broken into four **vertical-slice / tracer-bullet** issues, ordered
by dependency. Each cuts end-to-end and is independently verifiable.

**Artifact:** [`issues/`](issues/) — the four issue specs.

### 3. Implementation — `tdd`

Strict **red → green** loop, one test at a time, against a live test database:
write a failing test, watch it fail for the right reason, implement the minimum
to pass, repeat. Time-dependent behaviour was tested with `travel_to`, never
`sleep`.

**Artifact:** the **commit history** — one focused commit per slice:

```
Add CONTEXT.md glossary for the API rate-limiting slice
Add fixed-window API rate limiting (HTTP 429)
Source rate-limit settings from configuration.yml
Differentiate auth/anon limits, add X-RateLimit headers and i18n
```

## How AI fit the workflow

- **AI as adversary first, author second.** The grilling phase forced every
  trade-off (fixed-window vs alternatives, hand-rolled vs `rack-attack`, store
  choice, off-in-test) to be defended *before* implementation — so the code was
  a consequence of decisions, not the other way around.
- **Grounding over guessing.** Every architectural claim was checked against the
  actual 6.1.2 files; this caught real traps (the `:null_store` dev cache, the
  need to protect the existing 360+ API tests).
- **Tests as the contract.** TDD kept each slice honest and demoable.

## Full session transcript

[`session-transcript.md`](session-transcript.md) is a cleaned export of the
whole working session — user prompts, Claude's responses, and each tool *action*
in order (tool results, system reminders, and the embedded slash-command skill
bodies are collapsed for readability). The commit history, `CONTEXT.md`, and the
issue specs in this folder are the distilled artifacts.
