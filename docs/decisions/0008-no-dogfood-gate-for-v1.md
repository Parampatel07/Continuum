# 0008. No dogfooding week before v1.0

- **Date:** 2026-12-05
- **Status:** Accepted
- **Decided by:** Param (project owner)

## Decision
M3 is done with the docs and a demo GIF. The "one week of real laptop ⇄ phone use" gate and the KittyChat
migration are not required before the v1.0.0 release.

## Why
The owner already uses the original kit daily, and CI covers the hooks and installers on Linux, macOS and
Windows, including the real `curl | bash` and `irm | iex` installs.

## Consequences
- Next milestone is M4 (v1.0.0 release).
- Real-world bugs will come from users: triage issues quickly after launch.
