# fd_application

The application layer of Fasol Doctor: use cases and the ports they need.
Pure Dart. It depends on `fd_domain` only, and adapters (`fd_data`, `fd_content`,
`fd_inference`) implement its ports. See
`proposals/active/farmer-app-mvp/amendment-01-clean-architecture.md` §3.
