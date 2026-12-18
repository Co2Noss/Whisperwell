local addonName, ns = ...

-- The version this build reports. A packaged build replaces the placeholder in
-- the .toc. That stamp wins only when it is the same version or newer.
ns.VERSION = "1.5.0"

local function versionParts(v)
    local major, minor, patch = string.match(tostring(v or ""), "(%d+)%.(%d+)%.(%d+)")
    return tonumber(major) or 0, tonumber(minor) or 0, tonumber(patch) or 0
end

local function versionNewer(a, b)
    local a1, a2, a3 = versionParts(a)
    local b1, b2, b3 = versionParts(b)
    if a1 ~= b1 then
        return a1 > b1
    end
    if a2 ~= b2 then
        return a2 > b2
    end
    return a3 > b3
end
ns.VersionNewer = versionNewer

function ns.Version()
    local v = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version")
    if type(v) ~= "string" or v == "" or string.find(v, "@", 1, true) then
        return ns.VERSION
    end
    v = string.gsub(v, "^v", "")
    if versionNewer(ns.VERSION, v) then
        return ns.VERSION
    end
    return v
end

-- Release notes for the Changes page. Newest first, and the ten most recent
-- versions are kept. The first entry is the version this build reports.
ns.CHANGES = {
    {
        version = "1.5.0",
        current = true,
        tag = "Update",
        features = {
            {
                title = "Empty Screens That Help",
                desc = "Blank Hub, thread, History, and Who views now suggest a next step — play a demo, open Who, clear search, or start a whisper by name.",
            },
            {
                title = "Start From the Hub",
                desc = "Type a name on the empty hub to open a whisper. Online friends show as class tiles with presence dots; click one to talk. The + beside the gear starts a new whisper by name.",
            },
            {
                title = "Mood & Away Message",
                desc = "Set a short mood next to style sharing on Privacy — linked peers see it on your Peer Link badge. Edit your Away reply under the Away toggle ( /ww away still works ).",
                page = "Privacy",
            },
            {
                title = "Soft Discoverability",
                desc = "A quiet Peer Link unlocked line the first time a chat links. One-time prompts for combined friend whispers and Stranger Requests. /ww help lists every command in plain language.",
            },
            {
                title = "Support",
                desc = "A Support tab with Discord and GitHub link buttons, quick checks, a one-click /ww debug opener, and the full /ww command list.",
                page = "Support",
            },
            {
                title = "Welcome Tour",
                desc = "A skippable first-run walkthrough opens the Hub, plays a couple of demo whispers, and points at + / settings / Privacy. Replay with /ww tutorial or from Support. Forever skips the optional keybind tip.",
                page = "Support",
            },
            {
                title = "Theme Cards",
                desc = "Appearance picks your window theme from collapsible folders — Match your UI, Other addons, and nine Looks (Brass Night through Violet Mist). Each card shows an icon and name; the preview at the top follows your pick.",
                page = "Appearance",
            },
        },
        fixes = {
            "Friend presence updates no longer spike memory when you hover the Game Menu.",
            "Nicknames stay labels only — whispers and lookups still use the real character name, shown in small text under the nick.",
        },
    },
    {
        version = "1.4.5",
        tag = "Update",
        features = {
            {
                title = "Who Client Language",
                desc = "Who shows each peer's WoW client language so you can see which language they are running.",
                page = "Privacy",
                focus = "Enable User Discovery",
            },
            {
                title = "Peer Link & Group Chats",
                desc = "Peer Link and Whisperwell-only group chats are ready for everyday use. Forever names match whether the game shows a space or a hyphen. Accepted invites reopen closed rooms, and friends-only invites match trusted contacts.",
                page = "Privacy",
            },
            {
                title = "ConsolePort Cursor Frames",
                desc = "With ConsolePort installed, the whisper window, separate windows, Who, and History work with its UI cursor.",
            },
        },
        fixes = {},
    },
    {
        version = "1.4.4",
        tag = "Update",
        features = {
            {
                title = "Name Separator",
                desc = "Appearance can place a space, colon, pipe, dash, middle dot, angle bracket, double chevron, tilde, or double colon between the name and the message. Space is the default.",
                page = "Appearance",
                focus = "Name separator",
            },
            {
                title = "Combined Friend Whispers",
                desc = "Chat & Alerts can show Battle.net whispers and character whispers from the same friend in one thread. Off until you turn it on. Replies use the channel of the last message.",
                page = "Chat & Alerts",
                focus = "Combine Battle.net and character whispers",
            },
        },
        fixes = {},
    },
    {
        version = "1.4.3",
        tag = "Hotfix",
        features = {},
        fixes = {
            "Battle.net whispers: item, quest, and other game links arrive without color codes. Whisperwell restores those links so they stay clickable, and item links use the item's quality color.",
        },
    },
    {
        version = "1.4.2",
        tag = "Update",
        features = {
            {
                title = "GamePad Integration (WoW Forever & Retail)",
                desc = "Native C_GamePad support with combat-safe bindings: D-pad/bumpers cycle conversations, A focuses reply, B closes windows, X opens Quick Replies, Y opens Who, triggers scroll logs. Automatically yields in combat and supports ConsolePort UI cursor.",
            },
            {
                title = "Performance & Static Cleanup",
                desc = "Idle-gated Who cooldown ticks and Side strip refresh ticker, plus LuaLS / vscode-wow-api (.luarc.json) static checks.",
            },
        },
        fixes = {
            "Who window: Forever names show as First Last, a rate-limited Refresh button, whisper buttons beside peers, a Peer Link footnote, resize grip, and hover tips showing how each version was reported.",
            "User Discovery: zone is announced as a stable map/area id and localized on each client.",
            "Unlock mode: fixed the whisper preview sample staying stuck after exiting EllesmereUI unlock mode.",
        },
    },
    {
        version = "1.4.1",
        tag = "Hotfix",
        features = {},
        fixes = {
            "Appearance: optional incoming and outgoing message colors through EllesmereUI color pickers (theme body color until you pick), with the settings preview following them.",
            "User Discovery: Who ignored announces on WoW Lua 5.1. Peer Link contacts can still appear. /ww who refreshes only on WhisperwellDiscovery, so offline whispers no longer spam chat.",
            "Reply: Peer Link only, never on your own lines. Quotes stay out of the whisper/BNet body and paint as a teal blockquote in-thread.",
            "Who window: closes in combat and no longer uses keyboard propagate (combat taint / Esc eating keys).",
        },
    },
    {
        version = "1.4.0",
        tag = "Major Update",
        features = {
            {
                title = "Privacy & Peer Link Tab",
                desc = "Merged Peer Link and Privacy into one tab with granular toggles for typing indicators, read receipts, personal style sharing, nudges, and group invite policy.",
                page = "Privacy",
                setting = "Send typing indicator",
            },
            {
                title = "Live Contact Presence",
                desc = "Colored online, AFK, DND, and offline status dots on Hub rows and side strip tiles, plus current zone in the thread header from friends, Battle.net, and guild.",
            },
            {
                title = "Local Contact Controls",
                desc = "Right-click any contact to Mute notifications, set a custom Nickname (real name stays searchable), or get online and zone-change alerts.",
            },
            {
                title = "Reply & Quote",
                desc = "In Peer Link conversations, click [Reply] on a message to open a quote bar. Your reply stays clean on the whisper; Whisperwell paints a quoted line in the thread, and 1.4+ peers get the quote over Peer Link.",
            },
            {
                title = "Opt-In User Discovery",
                desc = "Public channel discovery (on by default, and you can turn it off in Privacy) to see other Whisperwell users outside your guild via /ww who or Open Who window, with share modes and a local hide list.",
                page = "Privacy",
                setting = "Enable User Discovery",
            },
            {
                title = "Stranger Requests",
                desc = "Optional Requests inbox (off by default) that routes whispers from non-friends, non-guildmates, and untrusted senders into a separate Requests pill with Accept, Delete, and Block actions.",
                page = "Privacy",
                setting = "Enable Stranger Requests",
            },
            {
                title = "Timed & Permanent Blocks",
                desc = "Block players for 1 day, 1 week, or Forever from the contact menu, with auto-expiry, combat-safe filtering, and an unblock list under Privacy.",
                page = "Privacy",
                setting = "BLOCKED PLAYERS",
            },
        },
        fixes = {
            "Emoji reactions now render on their own indented line underneath the message instead of crowding the end of the message line.",
            "Peer Link now gates unknown protocol-1 kinds before marking a sender as linked and uses capability flags so 1.3.2 and 1.4+ clients interoperate cleanly.",
        },
    },
    {
        version = "1.3.2",
        tag = "Hotfix",
        features = {},
        fixes = {
            "Keybinds: Toggle Whisperwell now appears in WoW's Key Bindings menu without unrecognized XML warnings at login. This fixes the warnings 1.3.1 introduced.",
        },
    },
    {
        version = "1.3.1",
        tag = "Major Update",
        features = {
            {
                title = "Update Notice",
                desc = "Know when a newer Whisperwell is out. At login, Whisperwell asks your guild which versions are running, and you get one chat line if a newer build is out.",
            },
            {
                title = "Tab Autocomplete",
                desc = "Dimmed suggestions appear as you type common WoW words and phrases. Press Tab to complete. It also learns the words you use most. Manage learned words, build a never-suggest list, or turn it off in Chat & Alerts.",
                page = "Chat & Alerts",
                focus = "AUTOCOMPLETE",
            },
            {
                title = "Quick Replies",
                desc = "A + button beside the emoji button opens your saved snippets. Click one to send it, or Shift-click to drop it into the reply box and edit first. Edit up to 10 snippets or turn the button off in Chat & Alerts.",
                page = "Chat & Alerts",
                focus = "QUICK REPLIES",
            },
            {
                title = "Long Whispers up to 800 Characters",
                desc = "The reply box takes 800 characters with a live counter. Long messages split on word boundaries and never break a hyperlink.",
            },
            {
                title = "Shift-Click Linking",
                desc = "Shift-click items, spells, quests, and achievements to insert them into a Whisperwell reply box.",
            },
            {
                title = "Drafts & Date Dividers",
                desc = "Unsent text is kept for each conversation, even across a reload. Today, Yesterday, and date dividers mark each new day in a thread.",
            },
            {
                title = "Window Scale, Sound Channel & Auto-Open",
                desc = "Scale the whisper window, separate windows, and mini card from 75% to 150%. Pick the Master or SFX sound channel. Optionally open the window out of combat when a new whisper arrives.",
                page = "Windows",
                focus = "Window scale",
            },
            {
                title = "Toggle Keybind",
                desc = "Whisperwell now has a Toggle Whisperwell entry in WoW's Key Bindings menu.",
            },
            {
                title = "Strip Overflow",
                desc = "When more tiles are open than fit on screen, choose Wrap (another row or column), +N tile (a menu of the rest), or Scroll (arrows and mouse wheel). Set it in Strip.",
                page = "Strip",
                focus = "Strip overflow",
            },
            {
                title = "Right-Click Settings",
                desc = "Right-click the Whisperwell icon beside the chat to open Settings. Left-click still opens the whisper window.",
                page = "Strip",
                focus = "SIDE STRIP",
            },
            {
                title = "Clickable Changelog",
                desc = "Click any feature row that has a Settings tab to jump straight to it.",
            },
            {
                title = "Single-Emoji Sizing",
                desc = "Messages containing only a single emoji or emoticon render larger in the thread log (28px by default, adjustable from 16px to 48px in Appearance).",
                page = "Appearance",
                focus = "Single emoji size",
            },
        },
        fixes = {
            "Shift-click linking: items, weapons, spells, quests, and achievements now insert into a focused Whisperwell reply box from every Blizzard source, including bags and the character sheet.",
            "Window drag: dragging the top bar no longer makes the hub or a separate window jump or bounce, including at window scales other than 100%.",
            "Window position: saved positions stay put when the window scale changes.",
            "Strip: tiles no longer run off the bottom or side of the screen.",
            "Guild invite: Retail Midnight 12.1.7 protects C_GuildInfo.Invite, so Invite to Guild now opens the copyable /ginvite dialog on both Retail and WoW Forever instead of triggering ADDON_ACTION_FORBIDDEN.",
            "Mini card: closing a conversation with the trash icon now closes the mini card beside the chat too, instead of leaving it open on the closed conversation.",
        },
    },
    {
        version = "1.2.3",
        tag = "Mini Patch",
        features = {
            {
                title = "Settings: 6 Focused Tabs",
                desc = "Reorganized Settings into Windows, Strip, Chat & Alerts, Peer Link, Appearance, and Changes. All saved settings are preserved.",
                page = "Windows",
            },
            {
                title = "Performance Pass",
                desc = "Typing indicators and read receipts update only the status bar without rebuilding the message log, Battle.net friend lookups are cached, and hidden Hub renders wait until shown.",
            },
        },
        fixes = {
            "One Window: closing the last conversation now clears the right pane to the empty state instead of leaving the closed chat visible.",
            "Cleanup: removed unused locale strings and deduplicated shared menu and prompt builders.",
        },
    },
}
