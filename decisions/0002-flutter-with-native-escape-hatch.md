# 0002 — Flutter, with a native escape hatch

- Status: accepted (2026-09-10)
- Source: [plan.md](../proposals/active/farmer-app-mvp/plan.md) decision D1, §11

## Context

The architecture document recommends native Kotlin. Its reasons are camera control, background work, on-device ML and performance on low-end phones (`raw/fasol-doctor-architecture-and-build-plan.md` §11). The owner chose Flutter.

The plan's reviewers expect native code to be needed for background sync and notifications rather than for the camera or inference (plan D1).

## Decision

- **Flutter 3.41.7** for all UI and flows, pinned with fvm (`.fvmrc`).
- **Domain logic in pure-Dart packages.** `fd_domain` and `fd_application` import no Flutter ([ADR-0010](0010-clean-architecture.md)).
- **Native only on evidence.** A native Kotlin plugin, behind a Dart interface, is written only when a spike misses its pass criterion. Spikes S1–S6 run in week 2 on the day-1 phones, and each records one number and one decision (plan §11).
- **Budget.** The Kotlin-capable engineer's time goes to background sync and notifications first.

## Consequences

- A failed spike swaps in a native implementation behind the same Dart interface. Nothing above that interface changes.
- The results below are the go/no-go record. Phase 1 is planned from them.

## Spike results (week 2)

Filled in by Task 14. Pass criteria are in plan §11 and are measured on the cheapest (2 GB / Android Go) phone.

| Spike | Measured | Pass? | Decision |
|---|---|---|---|
| S1 — live capture coaching in Dart | — | — | — |
| S2 — LiteRT inference on an isolate | — | — | — |
| S3 — download size, on-disk size, 16 KB alignment | — | — | — |
| S4 — background sync on a battery-killer OEM | — | — | — |
| S5 — Bangla rendering and audio auto-play | — | — | — |
| S6 — follow-up reminders surviving reboot, OEM kill and clock change | — | — | — |
