# Changelog

## v0.5.0

- Only bosses that drop Reals remind you. A built-in list covers Forever's dungeons, so Maraudon, Zul'Farrak, Uldaman and other lower dungeons stay quiet. Thanks to ForeverDungeonJournal, whose boss data the list comes from.
- Bosses that aren't on the list stay quiet, so raids and odd encounters like Ring of Law no longer set off false alarms. If one of them does give you a Real, it's marked as a dropper from then on.
- **Keep alert up until you loot** can no longer get stuck: the alert fades after 2 minutes, or as soon as you leave the dungeon.
- No reminder while your Reals are at the cap, since the boss can't give you one.
- Ravasaur Hunters in Shaper's Terrace is now recognised as a Real boss.
- New **Boss list** in the settings menu: every boss you've killed and what the addon will do for it. Left-click a boss to mute it, set it to always remind, or put it back to the list's choice; right-click to forget it.
- New commands: `/rr bosses`, `/rr mute [boss]`, `/rr unmute [boss]` and `/rr learn [boss]`. With no name they act on the last boss you killed.
- New option, **Only bosses that drop Reals** (on by default). Turn it off to be reminded on every boss again; muted bosses stay muted.
- A boss you've already looted today now always stays quiet until the daily reset, following the game's once-a-day rule. The "Skip bosses already looted today" switch is gone. `/rr reset` still clears today's list.

## v0.4.2

- First release on CurseForge. No gameplay changes from v0.4.1.

## v0.4.1

- New option, **Keep alert up until you loot**: the alert stays on screen until your Reals go up. Right-click it or type `/rr hide` to take it down early. Off by default; Test alert still times out.
- `/rr debug` prints every boss-kill and Reals event to chat, to track down kills that give no reminder.

## v0.4.0

- No more false alarms when farming: once you have looted a Real from a boss, that boss stays quiet until the daily reset. Tracked per character; hover the minimap icon or type `/rr today` to see the list, `/rr reset` to clear it.
- Redesigned settings menu with three themes: Horde, Alliance and Midnight. It starts on your character's faction; the theme also tints the on-screen alert.
- Simple on/off switches for the on-screen alert, sound, both chat messages and the minimap icon.
- Moving the alert no longer needs an unlock button: open the menu, press Test alert, and drag it. Reset position puts it back.
- `/real` and `/reals` open the menu as well as `/rr`.
- RealReminder now appears under Options > AddOns and in the minimap's addon list.

## v0.3.0

- Chat message with your running total every time you gain Reals.
- Settings window (`/rr` or left-click the minimap icon): toggle the on-screen alert, sound, chat messages and minimap icon; set the alert duration and text size; drag the alert to a new position.
- Minimap icon. Left-click for settings, right-click to test, hover to see your Reals.
- `/rr` now opens settings; use `/rr test` for a test reminder.

## v0.2.0

- The Reals link is a real, clickable currency link. Shift-click it to link Reals to other players.
- The bouncing alert can be clicked the same way.

## v0.1.0

- First release: bouncing on-screen alert, sound and chat reminder when a dungeon boss dies.
