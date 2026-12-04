# Whisperwell

**Whispers, next to the chat.**

![Whisperwell logo](https://raw.githubusercontent.com/Co2Noss/Whisperwell/main/Whisperwell/Media/logo.png)

Whisperwell keeps your whispers beside EllesmereUI chat, instead of leaving them in the default whisper popups. A side strip shows your recent conversations, and a whisper window holds the whole thread.

> **Version 1.3.1 — Major Update**
> Peer Link and **Whisperwell-only group chats** (with offline relay sync) are still in beta. We still need testers — if you run into anything or have ideas, please grab `/ww debug` and share feedback on [GitHub Issues](https://github.com/Co2Noss/Whisperwell/issues) or [Discord](https://discord.gg/wyGwzUSb6k)!

## What's new in 1.3.1

- **Update notice:** at login, Whisperwell asks your guild which versions are running. If a newer build is out, you get one chat line with where to download it.
- **Tab autocomplete:** dimmed suggestions appear as you type common WoW words. Press Tab to complete. It learns the words you use. Manage it in Chat & Alerts.
- **Quick Replies:** a + button beside the emoji button sends saved snippets in one click. Shift-click to edit first. Edit up to 10 in Chat & Alerts.
- **Long whispers up to 800 characters**, split on word boundaries without breaking links.
- **Shift-click linking:** items, spells, quests, and achievements insert into a Whisperwell reply box.
- **Drafts & date dividers:** unsent text is kept per conversation. Today and Yesterday dividers mark each day.
- **Window scale (75% to 150%),** a Master or SFX sound channel, and out-of-combat auto-open.
- **Strip overflow:** Wrap, +N tile, or Scroll when tiles do not fit.
- **Toggle keybind** in WoW's Key Bindings menu. Right-click the icon beside chat to open Settings.
- **Fixes:** Guild Invite on Retail opens a copyable `/ginvite` box instead of an addon-blocked error. Window drag and saved positions are steadier. The mini card closes with the trash icon.

## Requirements

- Retail Midnight 12.1.7, the 12.2 public test realm, and WoW Forever (interface 16001)
- **EllesmereUI Chat must be enabled.** That means either the full EllesmereUI suite with the Chat module on, or the standalone EllesmereUI Chat addon.
- If neither is installed, `/ww` shows a short notice and Whisperwell does not start.

## Side strip

![The whisper strip beside chat](https://raw.githubusercontent.com/Co2Noss/Whisperwell/main/screenshots/strip.png)

![Mini window and new-whisper notice beside EllesmereUI chat](https://raw.githubusercontent.com/Co2Noss/Whisperwell/main/screenshots/mini-window.png)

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

- **Whisperwell Peer Link:** when both players use Whisperwell, conversations automatically unlock a Sunwell badge, shared room themes, live typing indicators, read receipts, clickable inline emoji reactions, 40px emoji stamps (Shift-click an emoji), personal whisper font/color/mood, and a rate-limited nudge. Every peer feature can be toggled in Behavior settings.
- **Clickable links & trusted contacts:** URLs in whispers open a copyable link dialog. Links from strangers are amber with a safety warning; friends and saved trusted contacts are blue with no warning.
- **History browser & export:** `/ww history` (or the History button in Behavior settings) lets you search saved conversations across characters and export them as plain text, Markdown, JSON, or CSV.
- **Compact icon header:** Copy, Invite, Guild Invite, Who, Pin, Note, and Clear sit as hover-tooltip icons right in the title bar.
- **Unlockable notice & chat-tab clearance:** the strip starts above the chat tabs, and both the strip and the new-whisper notice can be moved in EllesmereUI unlock mode.
- Search that finds names and words
- Saved whispers, stored as Name-Realm, that come back after a reload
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

## Whisperwell Peer Link & Group Chats (Beta)

![Whisperwell Peer Link](https://raw.githubusercontent.com/Co2Noss/Whisperwell/main/screenshots/peer-link.png)

When two Whisperwell users whisper each other, the conversation links automatically over the `WHISPERWELL` addon channel:

- **Sunwell peer badge & shared room theme** (Sunwell, Arcane, Fel, Frost, Ember, Void, Rose)
- **Live typing indicator & read receipts** (`Seen`) in the thread footer
- **Inline emoji reactions** via `[+]` and **40px emoji stamps** via Shift-click in the emoji picker
- **Personal style** (font, color, mood tag) and a **Nudge** action in the conversation menu
- **Whisperwell-only group chats:** start one from a linked peer's menu or with `/ww group <name>`. Invites prompt to accept or decline, and online members relay messages so offline friends catch up when they log in (7 days / 200 messages per room).

## Commands

- `/ww` or `/whisperwell`: open or close the whisper window
- `/ww options`: open settings
- `/ww history`: open the history browser and exporter
- `/ww group <name>`: start a Whisperwell-only group chat (beta)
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
- Support & community Discord: https://discord.gg/wyGwzUSb6k

[![Discord](https://img.shields.io/badge/Discord-Join%20Server-5865F2?style=for-the-badge&logo=discord&logoColor=white)](https://discord.gg/wyGwzUSb6k)
