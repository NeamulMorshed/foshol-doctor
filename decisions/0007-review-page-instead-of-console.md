# 0007 — Review page instead of the field worker console

- Status: accepted (2026-09-10)
- Source: [plan.md](../proposals/active/farmer-app-mvp/plan.md) decision D2, §2.4, §6.3

## Context

The MVP cuts the field worker console (PRD features 25–32). But the escalation promise must still be kept: every case the model can't handle reaches a named human, and the answer reaches the farmer (PRD §8).

## Decision

A server-rendered, phone-friendly review page, built with Jinja and HTMX. It covers:

- **Replies.** Exactly three kinds: a pack diagnosis, a recorded voice reply, or a canned pre-recorded message. Nothing reaches a farmer as unreviewed free text.
- **Overrides.** Each needs a reason code and the reviewer's certainty. The agronomist adjudicates overrides before they enter training.
- **Gated steps and visits.** Confirming chemical (purchase) steps for a case, and scheduling field visits.
- **A blind-review sample.** 5–10% of confident cases are reviewed without the model's answer.
- **Alert approval.** No outbreak alert reaches farmers without a staff click.
- **Routing.** Cases route by union to a named worker, falling back to a central BRAC reviewer when the SLA runs out.

## Consequences

- Overrides come mostly from low-confidence, escalated cases. The blind-review sample corrects that bias.
- The page is online-only while field workers are often offline. The phone-friendly layout, the SLA fallback and the call-centre offer mitigate this.
- The console is the first post-MVP increment.
