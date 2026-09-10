# fd_farmer_ui

The farmer app's presentation layer: `lib/features/<feature>/presentation/` screens
and the notifiers that call use cases and expose immutable UI state.

Its `pubspec.yaml` lists no adapter package (`fd_data`, `fd_content`,
`fd_inference`), so a screen that imports one fails to compile. Adapters are wired
to ports in `apps/farmer_app/lib/bootstrap/` (amendment-01 rev 2 §3.1, §3.8).
Created empty in Task 6b; the first screens land in Phase 1.
