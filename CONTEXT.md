# Redmine API Rate Limiting

The language for the slice that adds API rate limiting to Redmine (ticket #43881, pillar 3).
This glossary is scoped to the rate-limiting concern only.

## Language

**API request**:
A request whose `params[:format]` is `xml` or `json` — the exact definition Redmine already uses in `ApplicationController#api_request?`. Rate limiting applies only to these.
_Avoid_: "REST call", "API hit" (use API request).

**Caller**:
The entity a rate-limit bucket is keyed on, resolved in priority order: authenticated **User** → **API key** → client **IP**.
_Avoid_: "client", "user" when you mean the keyed entity (a Caller may be anonymous).

**Rate limit**:
The maximum number of API requests a Caller may make within one Window.

**Window**:
The fixed time interval over which a Caller's API requests are counted before the count resets.

**API key**:
Redmine's per-User secret, sent as the `key` param or the `X-Redmine-API-Key` header (`ApplicationController#api_key_from_request`).

## Relationships

- A **Caller** is identified by an authenticated **User**, else an **API key**, else an **IP**.
- A **Rate limit** constrains one **Caller** over one **Window**.
- Rate limiting applies **only** to **API requests**, never to the HTML UI.

## Example dialogue

> **Dev:** "If two requests arrive with the same API key, are they the same Caller?"
> **Reviewer:** "Yes — both resolve to the same authenticated User, so they share one bucket. Two anonymous requests from the same IP also share a bucket; two from different IPs do not."

## Flagged ambiguities

- "user" was used to mean both the authenticated Redmine **User** and any client. Resolved: the keyed entity is the **Caller** (a User if authenticated, otherwise an API key, otherwise an IP).
