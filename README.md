# Who Menu

A World of Warcraft Forever addon that adds **Who** to the right-click menu of a player's portrait or name. It runs the same exact-name `/who` the game sends when you shift-click a name in chat. It also runs that search by itself for a player who whispers you or invites you to a group, and shows the answer to any `/who` in a small window.

## Requirements

- The WoW Forever client (Interface 16001). No other addons are needed.

## Install

Put this folder in `World of Warcraft/_forever_/Interface/AddOns/` and name it exactly `WhoMenu`. GitHub's "Download ZIP" unpacks to `WhoMenu-main`; rename it, because WoW only loads a folder whose name matches the `.toc` file inside it.

## Use

Right-click one of these and choose **Who**:

- a player's portrait (target or focus), or a party or raid member
- a name in chat, the friends list, the Who list, recent allies or a channel roster
- a member in the guild or community list

Battle.net friends don't get the entry. Opposite-faction players do on EllesmereUI's unit frames, which open the friendly player menu for everyone, but not on Blizzard's target frame. The entry is left out when the game hides a player's name from addons, which it does in some fights and instances.

### Automatic Who

The addon looks a player up when:

- they whisper you for the first time since you logged in or reloaded
- they invite you to a group
- they ask to join your group, or a group member suggests them

An invite or a request looks the player up again unless that happened in the last five minutes. Whispers from yourself and from GMs are skipped, and so is a name the game hides from addons.

The search goes out on your next key press or click in the world, not the moment the whisper arrives. The game only accepts a `/who` that a key press or a click started, so the addon holds it until then. While you play that's under a second. Searches are spaced five seconds apart, because the server refuses one that comes too soon, and one that waits two minutes without a key press is dropped. A key typed into the chat box doesn't count.

### The Who window

The answer to a `/who` is also shown in a small window, so it doesn't scroll away in chat. That goes for every search: the automatic ones, the menu entry, a shift-click and a typed `/who`. A search that finds nobody shows the game's "0 players total" line with the name that was asked for.

- Click anywhere on the window to close it. It also closes by itself, after 10 seconds unless you change that.
- Drag it to move it. It opens in the same place next time.
- It holds the last six lines. Answers that arrive while it's open are added to it.

The lines stay in chat as well. An answer long enough to open the game's own Who list isn't copied.

### Settings

`/whomenu` opens the settings:

- **Who on right-click menus**
- **Look up a player who whispers you for the first time**
- **Look up a player who invites you to a group**
- **Look up a player who asks to join your group**
- **Show Who answers in a window**
- **Close the window after** a number of seconds, up to 600. With 0 it stays until you click it.
- **Show the window** opens it with sample text, so you can drag it where you want it. **Reset its position** puts it back at the top of the screen.

Everything is on at first. The settings are saved per account.

### Other commands

- `/whomenu test` queues a search for your target, or for you with no player targeted, the way a whisper would. Press a key afterwards and the answer should appear.
- `/whomenu check` shows the search it would send for your target, or for you with no player targeted.
- `/whomenu debug` logs each step of a search to chat: the click, the menu, the search and the answer. Run it again to turn it off.

## How it works

Blizzard's `Menu.ModifyMenu` adds the entry, so no menu is replaced. The search is `WHO_TAG_EXACT` plus the full name, with the surname separator swapped by `C_NameUtil.ReplaceSurnameSeparatorWithLinkSeparator`, the way Blizzard builds it. `C_FriendList.SendWho` is called straight from the click, because the game drops a search an addon starts on its own. The answer appears wherever a typed `/who` would put it.

The automatic searches wait in a queue of at most five. A hidden frame that passes every key on to the game, and a hook on clicks in the world, send the oldest one. A search with no answer after five seconds is sent once more, in case the server refused it for coming too soon.

The window reads the answer from chat. For ten seconds after a search, each line added to a chat window is checked for the shape of a Who line: a bare player link, then a colon. A line a player typed never has that shape, because its link carries the chat line's ID.

## Tests

`lua5.1 tests/harness.lua WhoMenu.lua`, run from this folder, loads the addon against stubbed WoW API functions.
