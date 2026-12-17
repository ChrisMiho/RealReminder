# RealReminder

A tiny World of Warcraft addon for the **Forever** client that reminds you to loot your **Tarnished Undermine Reals** after a dungeon boss dies.

## What it does

When a boss dies you get:

- Bouncing on-screen text: "Loot your [Tarnished Undermine Real]!" (6 seconds, then fades)
- A raid-warning sound
- A reminder line in chat with a clickable Reals link

Click the link (in chat or on the bouncing alert) for the tooltip, or shift-click it to link Reals to other players.

## Install

1. Download `RealReminder-vX.Y.Z.zip` from the [latest release](https://github.com/ChrisMiho/RealReminder/releases/latest).
2. Extract it into `World of Warcraft\_forever_\Interface\AddOns\` so you end up with `AddOns\RealReminder\RealReminder.toc`.
3. Restart the game (or `/reload` if it was already installed).

## Commands

- `/rr` or `/realreminder` - fire a test reminder

## Tuning

Alert duration, bounce height and bounce speed are constants at the top of `RealReminder.lua`.

## License

[MIT](LICENSE)
