# Desktop Widgets: Plan Index

**Spec:** `docs/superpowers/specs/2026-12-01-desktop-widgets-design.md`

The spec is one design, built in four parts. Each part is its own plan file, written in full once the part before it lands, because each one builds on interfaces the previous part creates. No plan file contains placeholders.

| Part | File | Covers (spec §) | Status |
|---|---|---|---|
| 1 | `2026-12-01-desktop-widgets-01-foundation.md` | Spike (§9), shared folder, bar state migration, command channel, `superdock://` links (§3), widgets-only mode and onboarding (§4) | Written |
| 2 | `2026-12-01-desktop-widgets-02-ports.md` | The 35 ported bar tiles (§5); app-fed widgets with the "Open SuperDock" state and reloads per kind (§3.2); opening files and apps (§3.3); Now Playing reload-budget measurement (§9.2) | Done 2026-12-02 (inline); UI checks and the Now Playing budget measurement pending |
| 3 | `2026-12-01-desktop-widgets-03-new-widgets.md` | The 26 new widgets (§6.1); permissions flow (§3.6); iPhone health import (§6.2); Water M | Done 2026-12-02 (inline); UI checks pending (full plan §1.6) |
| 4 | `2026-12-01-desktop-widgets-04-docs-release.md` | `docs/desktop-widgets.md`, `docs/iphone-health-shortcut.md`, README, 1.2 release notes (§10.6), the 1.2.0 release | Done 2026-12-02 (inline); released 1.2.0 |

Some plumbing from spec §10.2 is deliberately moved later: the "Open SuperDock" state, reloads per kind and the permissions flow each land in the part that adds the first widget using them, rather than being built before anything needs them.
