---
name: release
description: Cut a RealReminder release by tagging main so CI publishes it to GitHub and CurseForge.
disable-model-invocation: true
---

Cut release `$ARGUMENTS` (a version like `v0.3.0`; if none was given, propose the next one from `CHANGELOG.md` and the latest tag, and confirm it with the user).

1. Confirm the user has tested the current code in game. If not, stop and ask.
2. Be on `main` with a clean tree, up to date with `origin/main`.
3. Run `luajit scripts/check.lua` and show the output. Stop on failure.
4. Make sure `CHANGELOG.md` has a section for this version at the top describing what changed for players. Commit it if you edited it.
5. Confirm the latest CI run on `main` is green: `gh run list --branch main --limit 1`.
6. Tag and push: `git tag vX.Y.Z && git push origin main vX.Y.Z`.
7. Watch the Release workflow: `gh run watch` on the run for that tag.
8. Verify the result and report the links: `gh release view vX.Y.Z --json url,assets`. The zip must contain `RealReminder/Libs/`.
9. If the log says the CurseForge upload was skipped, tell the user which piece is missing (`CF_API_KEY` secret or `X-Curse-Project-ID` in the TOC).

Use a `-beta` or `-alpha` suffix (for example `v0.4.0-beta1`) for a build that should not be offered as the stable release.
