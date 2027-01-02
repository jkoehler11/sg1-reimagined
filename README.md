# Stargate SG-1: Alliance Reimagined

> [!WARNING]
> **This is a very early alpha release.** Expect bugs, rough edges, missions that can get stuck, and things that change from one version to the next. Some of it has never been tried on any computer but the developer's. If something breaks, [please report it](#reporting-a-problem).

A fan remake of the cancelled game *Stargate SG-1: The Alliance* in Godot. The setup builds it on your own computer, out of your own copy of the December 2005 build: with new textures, faces, light and sound, and with the missions the 2005 build never had.

**[See the website](https://jkoehler11.github.io/sg1-reimagined/)** for the trailer, screenshots and downloads.

[![The trailer: ships over a planet, the gate opens, a fight with the Replicator queen](https://github.com/jkoehler11/sg1-reimagined/raw/media/trailer.webp)](https://github.com/jkoehler11/sg1-reimagined/raw/media/trailer.mp4)

**[Download the trailer](https://github.com/jkoehler11/sg1-reimagined/raw/media/trailer.mp4)** (97 seconds, with sound, 53 MB)

![Ruins in the jungle](installer/public/shots/ruins.jpg)

| | |
|---|---|
| ![The gate opens](installer/public/shots/burst.jpg) | ![Teal'c](installer/public/shots/tealc.jpg) |
| ![The Replicator queen](installer/public/shots/queen.jpg) | ![Anubis's mothership](installer/public/shots/flagship.jpg) |

**No file of the original game is here**, neither in this repository nor in the downloads: no maps, textures, sounds or speech. The pictures and the trailer were taken in the new game; in the trailer you hear some of the lines and music recorded for the original. Without the files of 2005 there is nothing to play, and please don't ask for them here.

## Contents

- [What is in it](#what-is-in-it)
- [What early alpha means](#what-early-alpha-means)
- [What you need](#what-you-need)
- [Installing](#installing)
- [Controls](#controls)
- [Updates](#updates)
- [RecompLauncher](#recomplauncher)
- [Reporting a problem](#reporting-a-problem)
- [Building without the window](#building-without-the-window)
- [Licence](#licence)

More to read:

| Page | What it is about |
|---|---|
| [Installing](docs/INSTALLING.md) | every step of the setup, disk space, where things are kept, moving and removing the game |
| [Playing](docs/PLAYING.md) | controls, weapons, orders to the team, enemies, settings, photo mode |
| [Missions](docs/MISSIONS.md) | all 21 missions, and which are from 2005 and which are new |
| [Troubleshooting](docs/TROUBLESHOOTING.md) | when the setup stops, the game does not start or runs slowly, and where the logs are |
| [Building and changing it](docs/BUILDING.md) | the command line, the source code, tests, making the installers |
| [How it works](HOW-IT-WORKS.md) | the long technical description of the game and its tools |
| [Credits](CREDITS.md) | where everything comes from |

## What is in it

- **A campaign of 21 missions**, with a prologue and the tutorial at Stargate Command. The maps, scripts, voices and music of 14 missions are those of 2005. The other seven had no map on the disc, and are new: their rooms, fights and goals were designed for this remake. [Missions](docs/MISSIONS.md) says which is which.
- **Scenes that were recorded and never shown.** The 2005 build holds speech that none of its maps plays, such as the opening with Anubis and Thor's call for help. Here they are staged and played.
- **Crystal Cave**, where you hold out against waves of Jaffa.
- **The team.** You are O'Neill, and Carter, Teal'c and Daniel fight beside you. You can give them a target or send them into cover.
- **New pictures.** Textures are enlarged up to four times by an AI model on your own graphics card. Ground, rock and plants use free scans. People have new heads, hair and clothes.
- **Modern settings:** first or third person, controller or mouse and keyboard, up to 4K, FSR 2, dynamic resolution, captions in three sizes, and a photo mode.

## What early alpha means

- **Not every mission has been played from start to end by a person.** Most of the testing is done by a program that walks through the levels. A mission can still get stuck; then begin the part again, or [choose the next one](docs/PLAYING.md#the-main-menu) in the menu.
- **Windows is the less tested side.** The setup and its start of the game were tried there in a virtual machine, but a whole build has not yet been run to its end on Windows. Linux is where the game is made.
- **It was made and measured on one computer** (Ryzen 9 5900X, Radeon RX 6600). Other graphics cards should work and have not been tried.
- **Captions are partly written by your computer**, which listens to recordings that have no text. Names can be misspelt.
- **Progress may not carry over** between versions while this is an alpha.

## What you need

| | |
|---|---|
| The game of 2005 | the December 2005 build: the archive as it was downloaded (.7z or .zip), or a folder with its files |
| System | Windows 10 or 11, or Linux with glibc 2.35 or newer (such as Ubuntu 22.04), 64 bit |
| Memory | 16 GB |
| Graphics | a card with Vulkan 1.2. Without one only the Quick textures can be built |
| Internet | while it builds: about 2 GB of free scans and tools |
| Disk | see below; an SSD is better |

Disk space for all missions. With fewer missions it is less, and the setup shows the number for what you chose:

| Textures | When done | While it builds | What it is |
|---|---|---|---|
| Quick | 23 GB | 26 GB | only enlarged, softer from near; for playing soon |
| **High** (suggested) | 24 GB | 32 GB | an AI model paints every texture finer |
| Full | 36 GB | 53 GB | High, and what you see close up in 4K; best left to run overnight |

How long it takes depends on your computer and your choice, from about an hour to most of a day. The setup measures your computer and says so before it begins. As an example, the start of the story with High textures took 70 minutes on the computer above.

## Installing

1. Take the setup for your system from the [Releases page](https://github.com/jkoehler11/sg1-reimagined/releases/latest):

   | System | File |
   |---|---|
   | Windows | `AllianceReimagined-VERSION-setup.exe` |
   | Linux | `AllianceReimagined-VERSION-setup-x86_64.AppImage` |
   | Debian, Ubuntu | `AllianceReimagined-VERSION-setup-amd64.deb` |

2. Start it. An AppImage first has to be allowed to run (`chmod +x`, or its properties in the file manager). Windows may warn about a program it does not know: More info, Run anyway.
3. Show it your archive or folder of 2005, and choose where the game is to stay.
4. Choose how fine the textures should be.
5. Choose the missions. The start of the story is always built: the prologue, the tutorial, missions 1, 2 and 5, and the Crystal Cave.
6. Press **Build the game**. You can use the computer meanwhile, and stop at any time: it goes on where it was.
7. Press **Play**.

The shortcut opens the same window again. There you press Play, or add missions and finer textures. [Installing](docs/INSTALLING.md) goes through each step.

To remove the game again, choose **Uninstall** in the same window.

## Controls

| | Keyboard and mouse | Controller |
|---|---|---|
| Move, look | W A S D, mouse | left stick, right stick |
| Run | Shift, held | left stick, pressed |
| Fire, aim closer | left button, right button | RT, LT |
| Reload | R | X |
| Use, pick up, drive | E | Y |
| Change weapon | Z and X, or 1 to 5 | D-pad left and right |
| Jump; held for 2 seconds, skip a scene | Space | A |
| Crouch | Ctrl or C | B |
| Team: attack what I aim at | G | LB |
| Team: into cover, and back | T | LB, held |
| First or third person | V | right stick, pressed |
| Show the objective | Tab | D-pad down |
| Pause and settings | Esc | Start |

The [whole list](docs/PLAYING.md#controls) has the torch, the map, the camera and photo mode as well.

## Updates

The game looks once at each start whether GitHub has a newer version, and offers it in the main menu. You can take it, leave it for later, or skip it. An update is small: it replaces the code, and then the setup builds only what has changed.

## RecompLauncher

The AppImage and `AllianceReimagined-VERSION-windows-x64.zip` hold a `recomplauncher.json`, which [RecompLauncher](https://recomplauncher.com) reads: show it your copy of 2005, choose the textures, and it builds and starts the game without the setup's window.

If you built the game with the setup already: in RecompLauncher open Settings, Bring Your Games, Pick a Folder, and choose the folder the game is in.

## Reporting a problem

First look at [Troubleshooting](docs/TROUBLESHOOTING.md). If that does not help, [open an issue](https://github.com/jkoehler11/sg1-reimagined/issues/new/choose) and say:

- the version, your system, graphics card and memory
- which mission and part, and what you did just before
- what happened, with a screenshot if it can be seen
- the log: [where it is](docs/TROUBLESHOOTING.md#where-the-logs-are)

Please don't attach files of the 2005 game, or ask for them.

## Building without the window

From a clone of this repository, with Python 3.14, FFmpeg and Godot 4.8 (in `engine/`):

```sh
python3 -m venv .venv && .venv/bin/pip install -r tools/requirements.txt
.venv/bin/python tools/build.py --game FOLDER_OF_2005 --level quick
./play.sh
```

[Building and changing it](docs/BUILDING.md) has the rest.

## Licence

[PolyForm Noncommercial 1.0.0](LICENSE.md): anybody may use, change and share the code, but not to make money with it. The programs in `decomp/` come from the preservation project
`stargate-alliance-decomp` and are under the [GPL 3](decomp/LICENSE).

This is a fan project. It has nothing to do with the owners of Stargate or of the game of 2005, to whom the names and everything converted from the original belong.
