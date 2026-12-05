# 0003. Ship the Claude Code plugin in v1.1

- **Date:** 2026-12-05
- **Status:** Accepted
- **Decided by:** Param (project owner)

## Decision
v1.0 ships the installer scripts only (files copied into the project). The plugin
(`/plugin install`, `/continuum:init`) ships in v1.1.

## Why
Copied files have no moving parts and already work in cloud sessions. Getting cloud sessions to load a plugin is harder.

## Consequences
Milestone M5 is the plugin. The v1.0 file layout must stay compatible so v1.1 can take over from it.
