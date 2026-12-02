local addonName, ns = ...

-- The version this build reports. A packaged build replaces the placeholder in
-- the .toc, and that value wins when it is there.
ns.VERSION = "1.2.2"

function ns.Version()
    local v = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version")
    if type(v) == "string" and v ~= "" and not string.find(v, "@", 1, true) then
        return (string.gsub(v, "^v", ""))
    end
    return ns.VERSION
end

-- Release notes for the Changes page. Newest first, and only the four most
-- recent versions are kept. The first entry is the version this build reports.
ns.CHANGES = {
    {
        version = "1.2.2",
        current = true,
        notes = {
            "Group chats now persist account-wide across reloads and alts, and reach Battle.net friends on whichever alt they swap to.",
            "Any group member can rename a group or pick a group icon (raid markers, class icons, or professions), synced to all members.",
            "Fixed: accepting a group invite now opens and lists the group right away, with a themed invite popup and Leave group support.",
            "Switching room themes now posts a notice in the chat showing who changed it from and to, and the Room theme menu shows a checkmark on the active theme.",
            "Per-chat Font menu lets you pick a font for each chat or group, applied on both your end and the other player's end.",
            "Closing a conversation now removes it from the list while keeping its history intact; the header Note icon is now a History shortcut.",
            "Added Behavior option to drag whisper windows from anywhere inside the window (top bar only by default).",
            "Fixed: guild invites now fire directly on Retail while keeping the /ginvite copy box on WoW Forever.",
        },
    },
    {
        version = "1.2.1",
        notes = {
            "Escape now closes the one window, or closes separate windows one at a time (most recently focused first), using WoW's UISpecialFrames with no combat keyboard taint.",
            "Fixed: Peer Link room themes now render above the window skin so they are clearly visible, with richer colors, a vertical gradient wash, header glow, 4-sided accent border, and input underline.",
            "Fixed: clicking and typing in the reply box works cleanly in the one window and separate windows when a room theme is active.",
        },
    },
    {
        version = "1.2",
        notes = {
            "Early beta for user-to-user Peer Link and Whisperwell-only group chats. Testers and feedback are very much appreciated!",
            "Peer Link: when two Whisperwell users talk, the conversation links up. You get a Sunwell badge, a shared room theme, live typing, read receipts, inline emoji reactions, 40px emoji stamps, a personal font, color and mood, and a nudge. Each part can be turned off in Behavior.",
            "Group chats for Whisperwell users only. Start one from a linked peer's menu, or with /ww group <name>. An invite asks you to accept or decline.",
            "Group messages reach people who were offline. Members pass messages along, and each member catches up when they log in. Messages are kept for 7 days, up to 200 per room.",
            "Links in whispers are clickable and open a copy box. Links from strangers are amber with a warning. Trusted contacts skip the warning.",
            "/ww history opens a browser that searches all your characters. Export a conversation as TXT, Markdown, JSON, or CSV.",
            "The title bar shows the current version and uses icons with hover tooltips: Copy, Invite, Guild Invite, Who, Pin, Note, and Clear.",
            "The strip starts above the chat tabs. The strip and the new-whisper notice can each be moved in unlock mode.",
            "The mini card flies out beside the tiles without covering them. Sending from the mini card or an individual window stays in that window and does not leak into General chat.",
            "Game AFK and DND notices for people you have a conversation with now show in Whisperwell instead of default chat, and messages you type no longer block your own away reply.",
            "On WoW Forever, guild invites show a /ginvite line to copy, because the game blocks the invite call from addons.",
            "/ww debug reports Peer Link state, groups, trusted contacts, and the notice positions.",
            "Fixed: peer room themes apply cleanly without color errors, title bar buttons respond to hover and clicks, and the list no longer leaves a gap.",
        },
    },
    {
        version = "1.1",
        notes = {
            "Copy a whole conversation from its title bar icon, or drag over one line to copy just that line.",
            "Add friend is in the conversation menu, and it is hidden when the person is already a friend. On WoW Forever it adds the first name and surname.",
            "The one window has an Unread filter that shows only conversations with unread messages.",
            "Whispers hidden during chat lockdown wait and join their conversation once WoW can read them. They are kept in memory for an hour and not through /reload.",
            "The window stays solid on the Auto and EllesmereUI themes when EllesmereUI skins it.",
        },
    },
}
