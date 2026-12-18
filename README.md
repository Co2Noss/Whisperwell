<p align="center">
  <img src="Whisperwell/Media/logo.png" alt="Whisperwell" width="220">
</p>

<h1 align="center">Whisperwell</h1>

<p align="center"><strong>Whispers, next to the chat.</strong></p>

<p align="center">Version 1.5.1a</p>

> **v1.5.1a — Appearance & window chrome hotfix.** Preview shows again on retail and Forever; Blizzard theme uses Whisperwell chrome with Blizzard colors; Auto/Ellesmere keeps a single close button. Replaces the yanked 1.5.1. **v1.5.0** brought empty screens that help, start from the hub, mood & away, a welcome tour, and theme cards in collapsible folders.

> **Privacy is yours to set.** Open **Settings → Privacy** (`/ww options`) to control typing indicators, read receipts, style sharing, nudges, User Discovery (`/ww who`), stranger Requests, and blocks. Discovery is for meeting other Whisperwell players — not for spam.

<p align="center">
  A side strip and a whisper window for EllesmereUI on retail World of Warcraft and WoW Forever.<br>
  A name on your server stays short. Anyone else is Character-Server.
</p>

<p align="center">
  <a href="https://github.com/Co2Noss/Whisperwell"><img src="https://img.shields.io/github/stars/Co2Noss/Whisperwell?style=for-the-badge&label=GitHub%20Stars%20%E2%AD%90&logo=github&color=yellow" alt="GitHub Stars"></a>
  <a href="https://www.curseforge.com/wow/addons/whisperwell"><img src="https://cf.way2muchnoise.eu/full_1840958_Downloads.svg?badge_style=for_the_badge" alt="CurseForge Downloads"></a>
  <a href="https://github.com/Co2Noss/Whisperwell/releases"><img src="https://img.shields.io/badge/version-1.5.1a-0cd29f?style=for-the-badge" alt="Version 1.5.1a"></a>
  <a href="https://discord.gg/wyGwzUSb6k"><img src="https://img.shields.io/badge/Discord-Join%20Server-5865F2?style=for-the-badge&logo=discord&logoColor=white" alt="Join Discord"></a>
</p>

## What's new in 1.5.1a
- **Fix:** Appearance preview is created fresh for each settings page again, so it shows on retail and Forever.
- **Fix:** Blizzard theme uses Whisperwell chrome with Blizzard colors (no DefaultPanel gold frame).
- **Fix:** Auto/Ellesmere no longer leaves a second close glyph after switching to another theme.
- **Fix:** Ellesmere Shell backdrop textures are quieted once; window top bars stay draggable after restyle.

## What's new in 1.5.0
- **Empty screens that help:** Hub, thread, History, and Who suggest a next step — demo, Who, clear search, or start a whisper.
- **Start from the hub:** name box, online-friend class tiles, and + for a new whisper by name.
- **Mood & Away message:** edit mood on Privacy and Away text under the Away toggle.
- **Soft discoverability:** Peer Link unlock toast, one-time opt-in prompts, `/ww help`, and a Support settings tab (links, quick checks, commands). Quick replies stay on the `+` button beside the reply box.
- **Welcome tour:** Skippable first-run walkthrough of Hub, strip demo whispers, + / settings, and Privacy. Replay with `/ww tutorial` or Support; Forever skips the optional keybind tip.
- **Theme cards:** Appearance picks your window theme from collapsible folders — Match your UI, Other addons, and nine Looks — with icon cards and a live preview.
- **Fix:** Friend presence updates no longer spike memory when you hover the Game Menu. Nicknames stay labels only — whispers still use the real character name.

## What's new in 1.4.5
- **Who client language:** Who shows each peer's WoW client language.
- **Peer Link & group chats:** ready for everyday use, with Forever name matching fixes.
- **ConsolePort:** whisper, Who, and History work with the ConsolePort UI cursor when installed.

## What's new in 1.4.4
- **Name separator:** Appearance can put a space, colon, pipe, dash, middle dot, angle bracket, double chevron, tilde, or double colon between the name and the message. Space is the default.
- **Combined friend whispers:** Chat & Alerts can show Battle.net whispers and character whispers from the same friend in one thread. Off until you turn it on. Replies use the channel of the last message.

## What's new in 1.4.3
- **Battle.net links:** item, quest, and other game links whispered through the Battle.net friends list stay clickable, and item links use the item's quality color. Character-to-character links were already fine.

## What's new in 1.4.2
- **GamePad Integration (WoW Forever & Retail):** Native `C_GamePad` support with combat-safe capture (automatically yields on entering combat) and optional **ConsolePort** UI cursor registration. D-pad/bumpers cycle conversations, A focuses reply, B closes windows, X opens Quick Replies, Y opens Who, and triggers scroll logs.
- **Who & Discovery upgrades:** Forever names display as `First Last`, rate-limited Refresh icon, per-row whisper buttons, resize grip, Peer Link footnote, hover tooltips with version provenance, and stable map/area zone IDs localized per client.
- **Performance & Static Cleanup:** Idle-gated Who cooldown ticks and Side strip refresh ticker, unlock-mode preview fix, and `.luarc.json` + LuaLS (`vscode-wow-api`) static checks.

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

## Download

[![CurseForge](https://img.shields.io/badge/CurseForge-FF784D?style=for-the-badge&logo=curseforge&logoColor=white)](https://www.curseforge.com/wow/addons/whisperwell)
[![GitHub](https://img.shields.io/badge/GitHub-121013?style=for-the-badge&logo=github&logoColor=white)](https://github.com/Co2Noss/Whisperwell)
[![GitHub Release](https://img.shields.io/badge/GitHub%20Release-121013?style=for-the-badge&logo=github&logoColor=white)](https://github.com/Co2Noss/Whisperwell/releases)

Install from CurseForge, from the GitHub release, or copy the `Whisperwell` folder into `World of Warcraft/_retail_/Interface/AddOns` on retail, or `World of Warcraft/_forever_/Interface/AddOns` on WoW Forever. The same folder runs on both.

Features, screenshots and commands: **[co2noss.github.io/Whisperwell](https://co2noss.github.io/Whisperwell/)**.

## Community

[![Issues](https://img.shields.io/badge/GitHub%20Issues-181717?style=for-the-badge&logo=github&logoColor=white)](https://github.com/Co2Noss/Whisperwell/issues)
[![Discord](https://img.shields.io/badge/Discord-5865F2?style=for-the-badge&logo=discord&logoColor=white)](https://discord.gg/wyGwzUSb6k)

Reproducible bugs go to [GitHub issues](https://github.com/Co2Noss/Whisperwell/issues). You can also join the [Discord server](https://discord.gg/wyGwzUSb6k) for support and beta feedback.

## Donate

[![PayPal](https://img.shields.io/badge/PayPal-00457C?style=for-the-badge&logo=paypal&logoColor=white)](http://paypal.me/Co2Noss)
[![Ko-fi](https://img.shields.io/badge/Ko--fi-F16061?style=for-the-badge&logo=ko-fi&logoColor=white)](https://ko-fi.com/co2noss)
[![GitHub Sponsors](https://img.shields.io/badge/GitHub%20Sponsors-EA4AAA?style=for-the-badge&logo=githubsponsors&logoColor=white)](https://github.com/sponsors/Co2Noss)

Whisperwell keeps a conversation beside EllesmereUI chat, instead of leaving it in the default whisper popups.

## AI

Whisperwell was made with AI. Pull requests on GitHub can use AI too. You own what you send. It still has to be your work, or work you have the right to send, and the [license](LICENSE) still applies. Every pull request is checked strictly before it is merged.

## Requirements

Retail Midnight 12.1.7, the 12.2 public test realm, and WoW Forever (interface 16001), still needing EllesmereUI Chat.

EllesmereUI Chat has to be on. That is either the standalone Chat addon, or the full [EllesmereUI](https://github.com/EllesmereGaming/EllesmereUI) suite with the Chat module enabled. The strip anchors to the main chat frame either way. If neither is installed, `/ww` opens a short notice and Whisperwell does not start. Login stays quiet.

## Side strip

Up to six tiles sit on the corner of the chat frame. Each tile is that person's class icon, plus an unread count. Initials stand in when the class is not known yet. Hover the chat frame and the recent ones rise. They sink again after a short delay. Unread tiles stay up.

Left-click a tile to open that conversation. Chat & Alerts settings choose what opens: the mini card beside the chat, the one window on that person, or only their window. Click the same tile again to close it. Right-click to pin, note, invite, ignore, or close. A new whisper can show a short preview above the tiles. The Sunwell on the strip opens the whisper window and shows the unread total.

The strip starts on a corner of chat. The Sunwell logo opens the window, and a count sits on it when something is unread. Tiles extend right, left, down, or up from that logo. The conversation card opens to the right, left, up, or down. Up to twelve tiles can sit on the strip.

The strip starts above the chat tabs on a corner of chat. Drag the strip or the new-whisper notice in EllesmereUI unlock mode. Reset position in the Whisperwell display settings puts both back on the chat frame. Drag the outer edge of the card to change its size.

A Sunwell button can sit on the minimap. Left-click opens the whisper windows, right-click opens settings, and dragging it around the minimap saves the spot. Display settings can hide that button, the chat icon, or the settings gear.

## Whisper window

`/ww` or `/whisperwell` opens the whisper window. The Sunwell sits in the title bar. Pinned conversations are first, with a small pin on the row. Search sits over the list. A name finds that person and any conversation that mentions them. A word finds every conversation whose messages contain it. The selected thread and the reply box are on the right. Clear all drops the unpinned conversations. A gear beside it opens Whisperwell settings. Escape closes the window. Drag the title to move it, and drag the bottom-right corner to resize it. Drag the gold divider to give the chat more room. The one window has an Unread filter that shows only conversations with unread messages.

The title bar holds hover-tooltip icons for Copy, Invite, Guild Invite, Who, Pin, Note, and Clear. Copy copies the whole conversation. Ctrl+A copies all of it in the thread, and dragging over one line copies just that line. URLs in whispers are clickable and open a copyable link dialog: links from strangers are amber with a safety warning, while friends and saved trusted contacts are blue with no warning. Right-click a contact to trust or stop trusting them, or to add them as a friend (hidden when they already are one). A narrow list drops the name and fills that column with the class icon. A few emoticons, such as :), show as emoji. A new whisper can flash the game icon on the taskbar while WoW is in the background.

## Whisperwell Peer Link & Group Chats

When both players use Whisperwell, conversations link automatically over the `WHISPERWELL` addon channel:

- **Sunwell peer badge & shared room theme** (Sunwell, Arcane, Fel, Frost, Ember, Void, Rose)
- **Live typing indicator & read receipts** (`Seen`) in the thread footer
- **Inline emoji reactions** via `[+]` and **40px emoji stamps** via Shift-click in the emoji picker
- **Personal style** (font, color, mood tag) and a **Nudge** action in the conversation menu
- **Whisperwell-only group chats:** start one from a linked peer's menu or with `/ww group <name>`. Invites ask you to accept or decline, and online members relay messages so offline friends catch up when they log in (kept for 7 days, up to 200 messages per room).
- **Privacy:** every peer signal above can be turned off in **Settings → Privacy**. See [Privacy](#privacy).

![Whisperwell Peer Link](screenshots/peer-link.png)

Window settings can switch that to a separate window per person. Each one has the logo, that person's class icon and name, and its own reply box. Clicking a window brings that whole window forward.

Saved lines come back in grey, so you can tell them from what was said this session. Timestamps can be off, 12-hour, or 24-hour. Readable whispers are kept out of the default chat. A whisper you send can bring that conversation forward when you are out of combat.

Incoming and outgoing sounds are chosen in Chat & Alerts. Whisper is the game tell. Any other name in the list is a sound registered with LibSharedMedia, including ones you added with SharedMedia.

## In game

One window. Search is over the list, and the open conversation is on the right.

![One whisper window](screenshots/one-window.png)

Separate windows. Each person has their own.

![Separate whisper windows](screenshots/separate-windows.png)

The strip beside chat. Tiles use the class icon, and the count is unread whispers.

![Whisper strip](screenshots/strip.png)

![Mini window and new-whisper notice](screenshots/mini-window.png)

## Looks and type

The window theme can stay on EllesmereUI, follow Blizzard, ElvUI, GW2 UI, W2UI, RealUI, or a minimal look, or pick one of nine extra looks (Brass Night through Violet Mist). Auto uses Blizzard colors when chat is set to Blizzard Style or Classic WoW UI. Whisperwell chrome stays the same shape on every theme; Match EllesmereUI, Soft, Compact, Class, and Inset change the look on top. On the Ellesmere theme the window, the card, the strip tiles, and the emoji grid use a small rounded corner. Soft fade, on the Look page, starts off and fades those windows in and out. Unread strip tiles stay visible. Sender names follow chat's class-color setting. A preview of the window sits at the top of the settings and follows those choices. The Changes tab is the changelog.

Type is separate. The font list is the EllesmereUI font, Blizzard, Blizzard Chat, EllesmereUI's bundled fonts, and SharedMedia. Message size, name size, and outline can each be set. Match EllesmereUI outline follows the font setting you already chose.

Settings are the Whisperwell section of the EllesmereUI options. `/ww options` opens that section.

## Commands

- `/ww` or `/whisperwell` — open or close the whisper window
- `/ww help` — list these commands in chat
- `/ww options` or `/ww config` — open the Whisperwell settings
- `/ww who` — open the Who window of discovered Whisperwell users
- `/ww history` — open the searchable history browser and exporter (TXT, Markdown, JSON, CSV)
- `/ww group <name>` — start a Whisperwell-only group chat
- `/ww demo` — play a few fake whispers so you can see the strip and the preview
- `/ww demo clear` — remove those fake conversations
- `/ww tutorial` — replay the welcome tour
- `/ww tutorial reset` — clear tutorial progress so it can offer again
- `/ww away your message` — set an away reply and turn it on
- `/ww away` — turn that reply on or off
- `/ww debug` — open a copyable diagnostic summary for troubleshooting or bug reports

The away reply sends only while you are flagged Away, and at most once every 15 minutes to the same person.

`/ww demo` plays four fake conversations beside the chat, then a second line from the first person, so a tile can arrive, pick up an unread count, and show the preview. Those conversations are not saved, and a reply to one is not sent. The same buttons are on the Display page.

## Saved whispers

Character whispers are stored for this character as Name-Realm, and they are there again after a reload. Battle.net whispers are stored the same way when the message text is readable, under that account id. A secret name is kept as Battle.net until the tag can be read. The demo is the exception: those lines are never written down. Notes are kept by Name-Realm across your characters.

A whisper whose text is hidden during chat lockdown, such as in combat, waits and joins its conversation once WoW can read it. That wait lasts an hour at most and is not kept through a `/reload`.

## License

Free to use in game. See [LICENSE](LICENSE). The source is public so you can read it and send pull requests. Please do not reupload Whisperwell or reuse its code or logo in another project.
