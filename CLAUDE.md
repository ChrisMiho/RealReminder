# RealReminder

WoW addon for the **Forever** client (Interface 16001). Reminds the player to loot Tarnished Undermine Reals after a boss kill.

# Commands

- Check (run after every change): `luajit scripts/check.lua`
- Install into the game for testing: `powershell -File scripts/install.ps1`
- Lint runs in CI only (luacheck is not installed locally): `gh run list --branch <branch>`

# Verifying

- `check.lua` only proves the files parse and the TOC is consistent. Behaviour can only be confirmed in game: install, ask the user to `/reload`, then `/rr test`.
- Say plainly when a change is installed but not yet confirmed in game.

# Conventions

- Files share state through the addon namespace (`local ADDON, ns = ...`), not globals. The only globals are `RealReminderDB` and the slash command.
- Every new `.lua` file must be added to `RealReminder.toc`, and every new WoW API global to `.luacheckrc`.
- New settings go in `ns.defaults` in `RealReminder.lua`; `ApplyDefaults` fills them in for existing users.
- User-visible changes get a line in `CHANGELOG.md` under the next version.
- The settings menu (`Options.lua`) is drawn from flat colour textures, not Blizzard templates. Anything with a colour must register a painter with `Skin()` so all three themes apply; never hard-code a theme colour in a widget.
- The CurseForge page text lives in `docs/curseforge.md` and its images in `media/`. Update both when the menu or feature list changes.

# Gotchas

- Forever's API is not documented anywhere reliable. Before using an API or frame template, grep the installed addons in the AddOns folder for a working example, and guard anything unverified (`pcall`, or `if X then`).
- Registering an unknown event throws, which is why events are registered through `pcall`.
- Looted-today tracking assumes each boss gives its Real once per daily reset, per character, and credits a Real gain to the most recent boss kill. This came from the user's play experience, not from documentation.
- `Bosses.lua` is generated: `luajit scripts/gen_bosses.lua "<AddOns>/ForeverDungeonJournal"`. Never edit it by hand. The journal's boss names don't always match the kill event's name ("Kirtonos the Herald" vs "Kirtonos"; "Ras Frostwhisper" vs "Ras Frostwhisperer"). Prefix matching covers dropped titles; add anything else to `ALIASES` in `RealReminder.lua`.
- Boss list: only bosses on the built-in list (or set to always) remind; unknown bosses stay quiet, like NovaInstanceTracker. The only learning is positive: a Real gained in a dungeon within 5 minutes of a kill makes that boss a dropper. Miss-based learning was removed in v0.5.0 because it caused false alarms and stuck "until looted" alerts. NovaInstanceTracker's `Modules/LootReminder.lua` is a useful cross-check for the boss list.
- Reals are a **currency** (ID 3469), not an item. Item 226404 is a leftover fallback and does not produce a link.
- `Libs/` is gitignored. The release packager downloads it from `.pkgmeta`; `install.ps1` borrows copies from other installed addons. The minimap code must keep working when the libs are absent.
- `## Version: @project-version@` in the TOC is filled in by the packager. Never hand-edit a version number; the git tag is the version.
- Only the plain `RealReminder.toc` is supported by the packager for Forever. Do not add a `_Forever.toc`.

# Releasing

Use the `/release` skill. Releases are cut by pushing a `vX.Y.Z` tag; CI builds and publishes. Never build or upload a zip by hand, and only tag when the user asks for a release.
