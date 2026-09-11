# Amendment 02 — Emulator-first spike development (Task 14, rev 1)

- Status: **approved** (2026-09-11). The owner approved in conversation ("approved").
- Amends: `phase-0-plan.md` Task 14 (§11 of `plan.md`). Does not amend `plan.md` §8.4 (phone purchase requirement stays as-is) or §9 (CI's existing `mobile-nightly` emulator job is unaffected).
- Why: T14 is currently blocked entirely on day-1 phones being in hand. Splitting spike *development* (emulator) from spike *verdict* (real phones) lets S1/S2/S5 scaffolding, wiring, and functional bugs get shaken out before phones arrive, without weakening the go/no-go decision itself.

## 1. What doesn't change

- §8.4's phone purchase list is unchanged: Android Go/2GB device, one Symphony/Walton, one aggressive battery-killer OEM, bought day 1.
- The **pass/fail numbers for the go/no-go decision are measured on real phones only**, exactly as written today. Emulator numbers never satisfy a **Pass:** criterion in `phase-0-plan.md`.
- `spikes/RESULTS.md` and ADR-0002 are still merged only from real-device results.

## 2. Per-spike treatment

| Spike | Emulator now? | Real phone (unchanged) |
|---|---|---|
| S1 — live capture coaching | **Yes, functional only.** Wire the camera stream, `FrameQuality`, and the coaching UI; confirm it runs without crashing and produces sane numbers. | Still the only source for the pass numbers: ≥5 fps, UI ≥50 fps, peak PSS ≤350 MB, 10 min stability, GPU artifact check. Real ARM chip and GPU are not emulated. |
| S2 — LiteRT inference | **Yes, functional only.** Confirm the interpreter loads, runs on the background isolate, and returns scores for the 20 test photos. | Still the only source for the <2s cold / <800ms warm thresholds. Emulator inference latency (host CPU/x86 or Apple Silicon translation) doesn't reflect target silicon. |
| S3 — size and 16KB alignment | No change. | `bundletool`/`zipalign`/`objdump` steps are already host-only (no device needed); the on-disk-after-install number still needs the cheapest phone. |
| S4 — background sync, battery-killer OEM | **No.** Not offered as an emulator option — this spike exists specifically to test real OEM battery/doze aggression, which emulators don't replicate. | Unchanged. |
| S5 — Bangla rendering and audio start | **Yes, for conjunct-rendering correctness only** (screenshot + reader review). | Still the only source for the <300ms audio-start threshold, and for confirming rendering on the phones' actual installed fonts/OEM skins. |
| S6 — follow-up reminders survive reboot/kill | **No.** Reboot, OEM swipe-kill, and multi-day real-time waits are meaningless on an emulator. | Unchanged. |

## 3. Process

- Emulator work for S1/S2/S5 can start on branch `spike/phase-0` immediately, without waiting for A6 (phone purchase).
- `spikes/RESULTS.md`'s table gets one added column: **Rig** (`emulator` or `<phone model>`), so an emulator functional-check is never mistaken for a pass/fail measurement when the table is read later.
- Step 9 (decide/record/merge) is unchanged: only real-phone rows count toward the go/no-go decision recorded in ADR-0002.

## Consequences

- T14 stops being fully blocked on phone arrival — S1/S2/S5 code can be written and functionally debugged in week 1, so week 2's real-phone time is spent measuring, not debugging.
- No change to the actual Flutter go/no-go rigor: every **Pass:** threshold in Task 14 still requires real hardware, exactly as originally planned.
- S3, S4, S6 get no benefit from this amendment — flagged here so nobody assumes otherwise later.
