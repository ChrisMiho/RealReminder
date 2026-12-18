# RealReminder

A tiny World of Warcraft addon for the **Forever** client that reminds you to loot your **Tarnished Undermine Reals** after a dungeon boss dies.

![Horde, Alliance and Midnight themes](media/themes.png)

## What it does

When a boss dies you get:

- Bouncing on-screen text: "Loot your [Tarnished Undermine Real]!"
- A raid-warning sound
- A reminder line in chat with a clickable Reals link

And every time you gain Reals, a chat line with your running total.

Only bosses that drop Reals remind you. A built-in list (from ForeverDungeonJournal's boss data) covers Forever's dungeons, and bosses not on it are learned as you play: a boss that gives you a Real is marked as a dropper, and one that gives none twice goes quiet. `/rr bosses` lists what it knows; `/rr mute` and `/rr unmute` (no name: the last boss killed) override any boss, and so does the Boss list in the settings menu.

Once you have looted a Real from a boss, that boss stays quiet until the daily reset, so farming the same boss does not spam you. `/rr today` lists the bosses looted today and `/rr reset` clears the list.

Click the Reals link (in chat or on the bouncing alert) for the tooltip, or shift-click it to link Reals to other players.

![The on-screen alert in each theme](media/alerts.png)

## Settings

Type `/rr`, `/real` or `/reals`, or left-click the minimap icon.

- On/off switches for the on-screen alert, the sound, each chat message and the minimap icon
- Alert duration and text size, or keep the alert up until you loot (right-click it or `/rr hide` to take it down)
- Three themes: Horde, Alliance and Midnight
- To move the alert, press **Test alert** in the menu and drag it where you want it

It is also listed under Options > AddOns. `/rr test` or a right-click on the minimap icon fires a test reminder.

## Install

Download `RealReminder-vX.Y.Z.zip` from the [latest release](https://github.com/ChrisMiho/RealReminder/releases/latest) and extract it into `World of Warcraft\_forever_\Interface\AddOns\`, so you end up with `AddOns\RealReminder\RealReminder.toc`. Then restart the game.

## Development

- `luajit scripts/check.lua` checks that everything parses and the TOC is consistent.
- `powershell -File scripts/install.ps1` copies the addon into your AddOns folder for testing.
- Pushing a `vX.Y.Z` tag builds and publishes a release. See [CHANGELOG.md](CHANGELOG.md) for history.

## License

[MIT](LICENSE)
