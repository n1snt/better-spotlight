# Better Spotlight

- Keep AppKit and shortcut handling on the main thread. Discover applications off it.
- Share the in-memory catalog. Never scan on a keystroke or poll while idle.
- Keep search and arithmetic in Rust. Convert OS types at the native boundary.
- Treat unreadable bundles as unavailable and invalid arithmetic as no result, never zero.
- Give each file one clear job. Port a reference test when one exists; otherwise use a small fixture and identify where expectations came from.
- Run `make test` and `make app`. Compare `make bench` results on the same Mac and display settings.
- Record decisions and their reasons in `docs/` in plain English.
- For versions, immutable tags, CI-built DMGs and release verification, follow `docs/releases.md`. Publishing requires explicit authorization for a version.
