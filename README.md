# RealReminder

A tiny World of Warcraft addon for the **Forever** client that reminds you to loot your **Tarnished Undermine Reals** after a dungeon boss dies.

## What it does

When a boss dies you get:

- Bouncing on-screen text: "Loot your [Tarnished Undermine Real]!"
- A raid-warning sound
- A reminder line in chat with a clickable Reals link

And every time you gain Reals, a chat line with your running total.

Click the Reals link (in chat or on the bouncing alert) for the tooltip, or shift-click it to link Reals to other players.

## Settings

Type `/rr` or left-click the minimap icon. You can turn each part on or off, change how long the alert stays up and how big it is, and drag it somewhere else on screen.

- `/rr` - open settings
- `/rr test` - fire a test reminder
- Right-click the minimap icon - fire a test reminder

## Install

Download `RealReminder-vX.Y.Z.zip` from the [latest release](https://github.com/ChrisMiho/RealReminder/releases/latest) and extract it into `World of Warcraft\_forever_\Interface\AddOns\`, so you end up with `AddOns\RealReminder\RealReminder.toc`. Then restart the game.

## Development

- `luajit scripts/check.lua` checks that everything parses and the TOC is consistent.
- `powershell -File scripts/install.ps1` copies the addon into your AddOns folder for testing.
- Pushing a `vX.Y.Z` tag builds and publishes a release. See [CHANGELOG.md](CHANGELOG.md) for history.

## License

[MIT](LICENSE)
