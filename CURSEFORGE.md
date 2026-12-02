# Whisperwell

**Whispers, next to the chat.**

![Whisperwell logo](https://raw.githubusercontent.com/Co2Noss/Whisperwell/main/Whisperwell/Media/logo.png)

Whisperwell keeps your whispers beside EllesmereUI chat, instead of leaving them in the default whisper popups. A side strip shows your recent conversations, and a whisper window holds the whole thread.

## Requirements

- Retail Midnight 12.1.7, the 12.2 public test realm, and WoW Forever (interface 16001)
- **EllesmereUI Chat must be enabled.** That means either the full EllesmereUI suite with the Chat module on, or the standalone EllesmereUI Chat addon.
- If neither is installed, `/ww` shows a short notice and Whisperwell does not start.

## Side strip

![The whisper strip beside chat](https://raw.githubusercontent.com/Co2Noss/Whisperwell/main/screenshots/strip.png)

Up to six tiles sit beside your chat frame. Each one shows that person's class icon and an unread count. Hover over chat and the recent tiles rise. Unread tiles stay up.

- Left-click a tile to open it, and click again to close.
- Right-click to pin, add a note, invite, ignore, or forget.

## One window

![The Whisperwell window](https://raw.githubusercontent.com/Co2Noss/Whisperwell/main/screenshots/one-window.png)

Pinned conversations come first. Search finds people by name and any conversation that mentions a word. The open thread sits on the right with its reply box. Drag the gold divider to give chat more room.

## Separate windows

![Separate whisper windows](https://raw.githubusercontent.com/Co2Noss/Whisperwell/main/screenshots/separate-windows.png)

Prefer a window per person? Each one has its own reply box, and clicking a window brings it forward.

## Themes

Auto follows your chat. You can also pick a fixed look: Blizzard, ElvUI, EllesmereUI, GW2 UI, W2UI, RealUI, or Minimal. Only the EllesmereUI theme rounds the corners.

![EllesmereUI theme](https://raw.githubusercontent.com/Co2Noss/Whisperwell/main/screenshots/theme-ellesmere.png)

![Blizzard theme](https://raw.githubusercontent.com/Co2Noss/Whisperwell/main/screenshots/theme-blizzard.png)

![GW2 UI theme](https://raw.githubusercontent.com/Co2Noss/Whisperwell/main/screenshots/theme-gw2.png)

## Features

- Search that finds names and words
- Saved whispers, stored as Name-Realm, that come back after a reload
- Pins, notes, and conversation history
- Copy a whole conversation from its title bar, or drag over one line to copy just that line
- Add friend from the conversation menu, hidden when they already are one
- Unread filter on the one window
- Whispers hidden during chat lockdown (such as in combat) wait and join their conversation once readable
- Incoming and outgoing sounds, including anything you add with LibSharedMedia
- Timestamps off, 12-hour, or 24-hour
- Away reply: sends once every 15 minutes while you are flagged Away
- Emoticons like `:)` show as emoji
- Optional soft fade (off by default)
- Optional minimap button
- Settings live in the Whisperwell section of the EllesmereUI options

## Commands

- `/ww` or `/whisperwell`: open or close the whisper window
- `/ww options`: open settings
- `/ww demo`: show a few fake whispers so you can see the strip and window
- `/ww demo clear`: remove the fake whispers
- `/ww away your message`: set an away reply and turn it on
- `/ww away`: turn the away reply on or off
- `/ww debug`: open a copyable diagnostic summary for bug reports

## Install

1. Download Whisperwell from CurseForge.
2. Copy the `Whisperwell` folder into your AddOns folder:
   - Retail: `_retail_/Interface/AddOns`
   - WoW Forever: `_forever_/Interface/AddOns`
3. Make sure EllesmereUI Chat is enabled, then log in.

## Troubleshooting

Run `/ww debug` in game to open a copyable diagnostic summary (it works even if EllesmereUI Chat is not detected). Press `Ctrl+C`, then paste it into the [Whisperwell Troubleshoot tool](https://co2noss.github.io/Whisperwell/#debug) to see what each line means or open a pre-formatted GitHub issue.

![Sample Whisperwell Debug output](https://raw.githubusercontent.com/Co2Noss/Whisperwell/main/screenshots/debug.png)

## Links and feedback

- Website: https://co2noss.github.io/Whisperwell
- Bug reports and source: https://github.com/Co2Noss/Whisperwell/issues
