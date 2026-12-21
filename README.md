# WHO DIS?!

*(a /who assistant)*

WHO DIS?! is a World of Warcraft Forever addon that runs `/who` for you when someone whispers you or invites you to a group, and shows the answer in a small window.

## Features

* Looks a player up the first time they whisper you, when they invite you to a group, and when they ask to join your group.
* Skips anyone on your friends list, Battle.net friends included, and anyone answering a whisper you sent them.
* Shows the answer to every `/who` in a small window. It's the same line the game prints in chat, with level, race, class, guild and zone. A `/who` you type and a shift-click on a name show up there as well.
* Click the window anywhere to close it, or let it close by itself after 10 seconds. Drag it to move it.
* Adds **Who** to the right-click menu of a player's portrait, a name in chat, and the friends, guild and group lists.
* You can switch each of these off.

Type `/whodis` in chat to open the settings.

## Install

**With WowUp:** open **Get Addons**, choose **Install from URL** and paste `https://github.com/Kautiontape/WhoDis`. WowUp will offer new versions as updates.

**By hand:** download `WhoDis-<version>-forever.zip` from the [latest release](https://github.com/Kautiontape/WhoDis/releases/latest) and unzip it into `World of Warcraft/_forever_/Interface/AddOns/`. You should end up with a `WhoDis` folder in there. Then restart the game. GitHub's "Source code (zip)" link won't work, because it unpacks to a folder name the game doesn't load.

WHO DIS?! needs the WoW Forever client (Interface 16001) and no other addons.

If you had Who Menu installed, this is the same addon under a new name. Delete the old `WhoMenu` folder, or you'll get two Who entries on every menu and every lookup will run twice. Your settings start over.

## Settings

`/whodis` opens a small settings window. Everything is on to begin with.

* Who on right-click menus
* Look up a player who whispers you for the first time
* Look up a player who invites you to a group
* Look up a player who asks to join your group
* Show Who answers in a window
* Close the window after a number of seconds. It's 10 to begin with and 600 at most. Set it to 0 and the window stays until you click it.

There are two buttons for the window's position. **Show the window** opens it with sample text so you can drag it where you want it, and it opens in that place from then on. **Reset its position** puts it back near the top of the screen.

Your settings apply to every character on the account.

## Commands

* `/whodis` opens the settings.
* `/whodis test` queues a lookup for your target, or for yourself with nobody targeted, the way a whisper would. Press a key afterwards and the answer should show up.
* `/whodis check` prints the search it would send for your target.
* `/whodis debug` logs each step of a search to chat. Type it again to turn it off.

## FAQ

**Why doesn't the answer show up the moment someone whispers me?**

The game ignores a `/who` that an addon sends by itself. WHO DIS?! holds the search until you press a key or click in the world, which is under a second while you're playing. Keys typed into the chat box don't count. WHO DIS?! drops a search that has waited two minutes.

**Three people whispered me and I only saw one answer right away. Why?**

The server refuses a `/who` that comes too soon after the last one, so lookups go out five seconds apart. It keeps only the newest five.

**Someone whispered me again and nothing happened.**

WHO DIS?! looks a player up on their first whisper since you logged in or reloaded. An invite looks them up again, unless that already happened in the last five minutes. It never looks up your own whispers or a GM's.

**I whispered someone, they answered, and nothing was looked up.**

Once you've whispered a player, their whispers aren't looked up until you log out or reload. An invite from them still is.

**A friend whispered me and nothing was looked up.**

WHO DIS?! doesn't look up players on your friends list, or the characters of your Battle.net friends. You can still look a friend up yourself with `/who` or the Who entry on their menu, and the answer shows in the window as usual.

**What does "0 players total" mean?**

The game found nobody by that name. The window shows that line next to the name it asked for.

**Does the answer still appear in chat?**

Yes. The window copies it and keeps the last six lines. An answer long enough to open the game's own Who list is left there.

**Why is the Who entry missing on some players?**

It's on a player's portrait (target or focus), a party or raid member, a name in chat, the friends list, the Who list, recent allies, a channel roster, and the guild and community lists. Battle.net friends don't get it. Opposite-faction players get it on EllesmereUI's unit frames but not on Blizzard's target frame. In some fights and instances the game hides player names from addons, and then the entry and the automatic lookups are both skipped.

## Reporting a problem

Open an [issue](https://github.com/Kautiontape/WhoDis/issues) and paste what `/whodis debug` printed.

## Development

`lua5.1 tests/harness.lua WhoDis.lua` runs the tests against stubbed game functions. Pushing a `v*` tag builds the release.
