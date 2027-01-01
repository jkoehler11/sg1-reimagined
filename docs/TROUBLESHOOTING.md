# Troubleshooting

[Back to the front page](../README.md)

This is a very early alpha, so some of this will be needed. If nothing here helps, [report it](../README.md#reporting-a-problem).

## The setup does not start

| What you see | What to do |
|---|---|
| Windows warns about an unknown program | More info, Run anyway. The program is not signed. You can [check its sum](INSTALLING.md#which-file) first |
| Windows: it asks for WebView2 | say yes, and install the Evergreen Runtime from Microsoft's page |
| Linux: nothing happens with the AppImage | allow it to run: `chmod +x FILE`. Start it from a terminal to see what it says |
| Linux: an error about `GLIBC` | the system is too old: glibc 2.35 is needed (Ubuntu 22.04, Debian 12 or newer) |
| Linux: an error about FUSE | start it with `APPIMAGE_EXTRACT_AND_RUN=1 ./FILE`, or use the `.deb` |
| The window is black | close it and start it again. A running build stops with it, and goes on where it was |

## My copy of 2005 is not accepted

The setup needs the December 2005 build with all of its folders, and crosses out what is missing. If you unpacked it yourself, choose the folder that has `Maps`, `System` and `Textures` in it. Or give it the archive itself, without unpacking. An archive that was not downloaded to its end cannot be read: download it again.

## The setup stopped

The window says which step failed and why. **Logs** opens the folder, and **Try again** goes on from there; what is finished is not done again.

| Why | What to do |
|---|---|
| Too little room | free some space, then try again. [How much is needed](INSTALLING.md#step-2-textures) |
| A download failed | the setup tries again by itself. If it does not help, check the connection, a firewall or a proxy |
| Too little memory | close other programs, above all browsers and games, then try again |
| The graphics card stopped answering, or the pictures take for ever | update its driver. Or go back and choose Quick, which does not use the card |
| The same step fails every time | [report it](../README.md#reporting-a-problem) with that step's log |

## Vulkan is missing

High and Full are greyed out when the setup finds no graphics card with Vulkan. Install the newest driver from the maker of the card, on Linux the Vulkan package of your distribution (`mesa-vulkan-drivers` on Debian and Ubuntu for AMD and Intel), and start the setup again.

## The game does not start

- Start it from the setup with **Play**, not from a file in its folder.
- Open the setup again. If it offers to finish something, do that first.
- Look into the [game's log](#where-the-logs-are).

The first start takes longer, because the graphics card prepares its programs and the game takes the small pictures it needs for the captions and the loading screen.

## It runs slowly

In this order, under Esc or Start:

1. Display, **Upscaling (FSR 2)**: Quality, then Balanced.
2. Display, **Dynamic resolution**: aim for 45 or 60 fps.
3. Graphics, **Shadows** and **Light and reflections** a step lower. These two cost the most.
4. Graphics, **Textures** to 2K or 1K, if it stutters or the card has less than 8 GB of its own memory. That takes effect with the next map.
5. Display, **Resolution** a step lower.

For comparison: a Radeon RX 6600 at 2560x1440 with the High preset and without dynamic resolution needs about 15 to 20 ms a frame in mission 2.

## I am stuck in a mission

- Press Tab, or D-pad down, for the objective. The diamond on the mini-map shows where it is.
- Is one of the team needed? Call them back from cover with T, or LB held.
- Begin the part again with Continue in the main menu, or go on with the next one: New Campaign, Choose a Part. See [Missions](MISSIONS.md#when-a-mission-gets-stuck).

## A caption is wrong

Recordings without a text are written down by your own computer, and it mishears some names. That is known. You can correct them in `content/words.json` in the game's folder, with the recording's name and its words: `{"NAME": "the right words"}`.

## Settings are broken

Close the game and delete `settings.cfg` in the [folder with settings](INSTALLING.md#where-things-are-kept). The game makes a new one. `progress.cfg` beside it is your progress.

## Where the logs are

| Log | Where |
|---|---|
| The build | `content/build` in the game's folder: one file for each step, and `said-build.txt` with everything the setup was told. In the setup, the button **Logs** opens it |
| The game | the folder `logs` beside the settings. `godot.log` is the last run, the older ones have a date in their name |

The settings are in `%APPDATA%\Godot\app_userdata\Alliance Reimagined` on Windows and `~/.local/share/godot/app_userdata/Alliance Reimagined` on Linux. Logs can hold the names of your folders, and with them your user name. Look through them before you post them.
