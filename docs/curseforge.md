# CurseForge listing

Everything to paste into the CurseForge project page. Images are in `media/`.

## Project fields

| Field | Value |
| --- | --- |
| Name | RealReminder |
| Game | World of Warcraft |
| Game version | Forever (Interface 16001) |
| Main category | Boss Encounters (or the closest match offered) |
| Extra categories | Dungeons & Raids, Miscellaneous (whichever are offered) |
| License | MIT License |
| Source | https://github.com/ChrisMiho/RealReminder |
| Issues | https://github.com/ChrisMiho/RealReminder/issues |
| Logo | `media/logo.png` (400 x 400), or `media/logo@2x.png` (800 x 800). Regenerate with `python scripts/make_logo.py` |

## Summary

One line, shown in search results (under 250 characters):

> Never leave a Tarnished Undermine Real on a boss again. A bouncing alert, a sound and a chat reminder the moment a boss dies, plus a running count of your Reals.

## Images to upload

Upload these to the project's image gallery, in this order. The first is the best featured image.

1. `media/themes.png` - "Horde, Alliance and Midnight themes"
2. `media/alerts.png` - "The on-screen alert in each theme"
3. `media/menu-horde.png` - "Settings menu, Horde theme"
4. `media/menu-alliance.png` - "Settings menu, Alliance theme"
5. `media/menu-midnight.png` - "Settings menu, Midnight theme"

## Description

Paste this into the description editor in Markdown mode. The two image links point at the GitHub repo's `main` branch, so they resolve once `media/` is merged there.

---

**Never leave a Real on a boss again.**

RealReminder is a small addon for WoW Forever that does one job: the moment a boss dies, it tells you to loot your **Tarnished Undermine Real**.

![Horde, Alliance and Midnight themes](https://raw.githubusercontent.com/ChrisMiho/RealReminder/main/media/themes.png)

## What you get

- **A bouncing on-screen alert** when a boss dies, so the reminder is in front of you while you're still looking at the corpse
- **A sound cue** for when you're already running to the next pull
- **A chat reminder** with a clickable Reals link
- **A running total** in chat every time you gain Reals
- **Only bosses that drop Reals**: a built-in list of Forever's Real bosses, plus learning for anything it doesn't know. Maraudon and other low dungeons stay quiet
- **No false alarms** when farming: a boss you have already looted today stays quiet until the daily reset
- **A boss list** to mute any boss, or make one always remind
- **A minimap icon** that shows your Reals and the bosses you've looted today on hover

Shift-click the Reals link, in chat or on the alert itself, to link it to your party. They don't need the addon to see it.

![The on-screen alert in each theme](https://raw.githubusercontent.com/ChrisMiho/RealReminder/main/media/alerts.png)

## Make it yours

One small menu, no clutter.

- Switch each cue on or off independently
- Choose how long the alert stays up and how big it is, or keep it up until you actually loot
- Turn off "skip bosses already looted today" if you'd rather be reminded every kill
- Press **Test alert** and drag the alert wherever you want it
- Pick a theme: **Horde**, **Alliance** or **Midnight**. It starts on your character's faction.

## How to open it

- Type `/rr`, `/real` or `/reals`
- Left-click the minimap icon (right-click fires a test alert)
- Options > AddOns > RealReminder

## Commands

| Command | What it does |
| --- | --- |
| `/rr` | Open the settings menu |
| `/rr test` | Fire a test alert |
| `/rr today` | List the bosses you've looted today |
| `/rr reset` | Clear today's looted list |
| `/rr hide` | Take the alert down early |
| `/rr bosses` | List the bosses you've killed and whether they drop Reals |
| `/rr mute [boss]` | Never remind for a boss (no name: the last boss killed) |
| `/rr unmute [boss]` | Always remind for a boss |
| `/rr learn [boss]` | Undo a mute or unmute |

## Good to know

- Built for the **Forever** client.
- Lightweight: it only does anything when a boss dies or your Reals change.
- Free and open source under the MIT license.

Found a bug or have an idea? Open an issue on [GitHub](https://github.com/ChrisMiho/RealReminder/issues).

---

## Publishing steps

1. Create the project on CurseForge with the fields above, the logo, the summary and the description.
2. Upload the gallery images.
3. Copy the numeric **Project ID** from the project page and add it to `RealReminder.toc` as `## X-Curse-Project-ID: <id>`.
4. Create an API token in your CurseForge account settings and store it as the `CF_API_KEY` secret on the GitHub repo.
5. Push a version tag. The Release workflow uploads the file to CurseForge and GitHub.

CurseForge reviews new projects before they go public, so the page may not be visible straight away.
