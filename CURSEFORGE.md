# Whisperwell

**Whispers, next to the chat.**

![Whisperwell logo](https://raw.githubusercontent.com/Co2Noss/Whisperwell/main/Whisperwell/Media/logo.png)

Whisperwell keeps your whispers beside EllesmereUI chat, instead of leaving them in the default whisper popups. A side strip shows your recent conversations, and a whisper window holds the whole thread.

> **Version 1.4.5 — Who language, Peer Link out of beta, ConsolePort frames**
> Who shows each peer's WoW client language. Peer Link and Whisperwell-only group chats leave beta with Forever name matching fixes. ConsolePort can cursor the whisper, Who, and History windows. Feedback welcome on [GitHub Issues](https://github.com/Co2Noss/Whisperwell/issues) or [Discord](https://discord.gg/wyGwzUSb6k)!

> **Privacy is yours to set.** Open **Settings → Privacy** (`/ww options`) to control typing indicators, read receipts, style sharing, nudges, User Discovery (`/ww who`), stranger Requests, and blocks. Discovery is for meeting other Whisperwell players — not for spam.

## What's new in 1.4.5
- **Who client language:** Discovery announces your WoW locale. The Who window shows a Language column and tooltip.
- **Peer Link & group chats:** out of beta. Forever First Last / First-Last membership and whisper targets match consistently; accepted invites reopen closed rooms.
- **ConsolePort:** whisper window, separate windows, Who, and History register for the ConsolePort UI cursor when that addon is installed.

## What's new in 1.4.4
- **Name separator:** choose a space, colon, pipe, dash, middle dot, angle bracket, double chevron, tilde, or double colon between the name and the message. Space stays the default.
- **Combined friend whispers:** optional toggle in Chat & Alerts. Battle.net whispers and character whispers from the same friend share one thread. Replies use the channel of the last message.

## What's new in 1.4.3
- **Battle.net links:** item, quest, and other game links whispered through the Battle.net friends list stay clickable, and item links use the item's quality color.

## What's new in 1.4.2
- **GamePad Integration (WoW Forever & Retail):** Native `C_GamePad` support (combat-safe, auto-yields in combat) plus optional **ConsolePort** UI cursor support.
- **Who & Discovery upgrades:** Forever `First Last` names, rate-limited Refresh icon, per-row whisper buttons, resize grip, hover tooltips, and stable localized zone IDs.
- **Performance & Fixes:** Idle-gated Who/Side ticks and unlock-mode preview fix.

## What's new in 1.4.1

- **Optional message colors:** pick incoming and outgoing body colors in Appearance (theme body color until you choose). The settings preview follows them.
- **User Discovery & Who:** Peer Link contacts show up again on WoW Lua 5.1. `/ww who` refreshes only on WhisperwellDiscovery, so offline whispers no longer spam chat. The Who window closes in combat and no longer eats Esc / keys.
- **Reply & Quote:** Reply stays Peer Link only and never appears on your own lines. Quotes stay out of the whisper body and paint as a teal blockquote in-thread.

## What's new in 1.4.0

- **Privacy & Peer Link tab:** typing, seen, style sharing, nudges, and group invite policy live in one Privacy tab.
- **Live contact presence:** online / AFK / DND / offline dots on Hub rows and strip tiles, plus current zone in the thread header.
- **Local contact controls:** mute notifications, set a nickname (real name stays searchable), and get online / zone-change alerts.
- **Reply & Quote:** in Peer Link chats, click `[Reply]` on a message for a quote bar. The whisper stays clean; Whisperwell shows a quoted line in-thread, and 1.4+ peers get the quote over Peer Link.
- **User Discovery:** on by default (turn off in Privacy). Browse other Whisperwell users with `/ww who` or Open Who window.
- **Stranger Requests:** optional Requests inbox (off by default) for non-friends / non-guild / untrusted senders, with Accept, Delete, and Block.
- **Timed & permanent blocks:** 1 day, 1 week, or Forever, with auto-expiry and an unblock list under Privacy.
- **Fixes:** emoji reactions sit on their own indented line; Peer Link capability flags keep 1.3.2 and 1.4+ clients interoperable.

## Privacy

Everything that shares presence or Peer Link signals lives under **Settings → Privacy** (`/ww options`):

- **Typing indicator & read receipts** — send or withhold “is typing…” and Seen.
- **Share personal style & mood** — font, color, and mood tag with linked peers.
- **Allow nudges** — rate-limited attention chime from linked peers.
- **User Discovery** — join WhisperwellDiscovery so others can find you with `/ww who` (on by default; turn off anytime). Who is for meeting players and trying Peer Link, not for spam.
- **Stranger Requests** — optional inbox for non-friends / non-guild / untrusted whispers (off by default).
- **Blocks** — mute someone for 1 day, 1 week, or Forever, with an unblock list in the same tab.

Per-contact Mute, Nickname, and online/zone alerts are on the contact menu.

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

- **Whisperwell Peer Link:** when both players use Whisperwell, conversations automatically unlock a Sunwell badge, shared room themes, live typing indicators, read receipts, clickable inline emoji reactions, 40px emoji stamps (Shift-click an emoji), personal whisper font/color/mood, and a rate-limited nudge. Every signal can be turned off under **Privacy**.
- **Privacy tab:** typing, Seen, style sharing, nudges, User Discovery, stranger Requests, and timed or permanent blocks — all in **Settings → Privacy**.
- **Presence, discovery, reply/quote:** status dots and zone, `/ww who` discovery, Reply/Quote on Peer Link peer lines.
- **Optional message colors:** incoming and outgoing body colors in Appearance, with the settings preview matching.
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

## Whisperwell Peer Link & Group Chats

![Whisperwell Peer Link](https://raw.githubusercontent.com/Co2Noss/Whisperwell/main/screenshots/peer-link.png)

When two Whisperwell users whisper each other, the conversation links automatically over the `WHISPERWELL` addon channel:

- **Sunwell peer badge & shared room theme** (Sunwell, Arcane, Fel, Frost, Ember, Void, Rose)
- **Live typing indicator & read receipts** (`Seen`) in the thread footer
- **Inline emoji reactions** via `[+]` and **40px emoji stamps** via Shift-click in the emoji picker
- **Personal style** (font, color, mood tag) and a **Nudge** action in the conversation menu
- **Whisperwell-only group chats:** start one from a linked peer's menu or with `/ww group <name>`. Invites prompt to accept or decline, and online members relay messages so offline friends catch up when they log in (7 days / 200 messages per room).
- **Privacy:** turn any of the above off in **Settings → Privacy** (`/ww options`).

## Commands

- `/ww` or `/whisperwell`: open or close the whisper window
- `/ww options`: open settings
- `/ww who`: open the Who window of discovered Whisperwell users
- `/ww history`: open the history browser and exporter
- `/ww group <name>`: start a Whisperwell-only group chat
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
