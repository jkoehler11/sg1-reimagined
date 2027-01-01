# Building and changing it

[Back to the front page](../README.md)

For those who want to build without the setup's window, or change something. [How it works](../HOW-IT-WORKS.md) describes the game and every tool in more detail.

## What is where

| Folder | What |
|---|---|
| `prototype/` | the game: GDScript for Godot 4.8. There is one small scene, and everything else is made in code |
| `tools/` | Python tools that turn the files of 2005 into `content/`. Each explains itself at its head |
| `decomp/` | readers for the original's file formats, from the project `stargate-alliance-decomp` (GPL 3) |
| `assets/` | measurements, fonts and the picture of the Earth, which the tools need |
| `installer/` | the setup: Rust, Tauri and Vue 3 |
| `content/` | not here: what the tools make on your computer |
| `engine/` | not here: Godot and the upscaler |

## Building on Linux from a clone

You need Python 3.14, FFmpeg, 16 GB of memory and a graphics card with Vulkan. The setup brings the first two along; here you install them yourself.

```sh
git clone https://github.com/jkoehler11/sg1-reimagined.git && cd sg1-reimagined
python3 -m venv .venv && .venv/bin/pip install -r tools/requirements.txt
mkdir engine && touch engine/.gdignore
```

Then put into `engine/`:

- `Godot_v4.8-stable_linux.x86_64`, unpacked, from [Godot's releases](https://github.com/godotengine/godot/releases/tag/4.8-stable)
- for High and Full, `realesrgan-ncnn-vulkan` with its models in `engine/upscaler/`, from [Real-ESRGAN's releases](https://github.com/xinntao/Real-ESRGAN/releases/tag/v0.2.5.0)

And build:

```sh
.venv/bin/python tools/build.py --game FOLDER_OF_2005 --estimate      # how long each level takes here
.venv/bin/python tools/build.py --game FOLDER_OF_2005 --level high    # quick, high or full
./play.sh
```

| Option | What it does |
|---|---|
| `--level quick`, `high`, `full` | how fine the textures are. Later, a higher level only adds what is missing |
| `--missions 7,12` | beside the start of the story only these. Also `all` or `none`. Missions that are there stay |
| `--list` | what would run now, and why |
| `--keep` | keeps the source pictures: later changes are quicker, for 4 to 18 GB |
| `--until STEP` | stops after this step |

It can be stopped at any time, and the same command goes on. `content/build.json` holds a fingerprint of each finished step, so after a change only the steps run again that depend on it. Each step has a log in `content/build/`.

## Changing the game

There is no build step for the game itself: change a script in `prototype/` and start `./play.sh`.

```sh
prototype/check.sh                                         # reads every script; no output means no errors
SG1_MAP=M02A ./play.sh                                     # starts in a certain map
prototype/guard.sh prototype/run-test.sh DIR 0 960x540     # plays by itself, off the screen; pictures and log.txt go to DIR
```

Tests are runs of the game with variables that say what to try. Some of them:

| Variable | What it tries |
|---|---|
| `SG1_MAP=M02A SG1_ROUTE=1` | walks through a part as a player has to |
| `SG1_MAP=M01A SG1_SWARM=1` | the fights with Replicators |
| `SG1_MAP=M01A SG1_BOSS=QueenComes` | the bar of a boss against the health it has |
| `SG1_PEOPLE=1` | photographs everybody in a plain room |
| `SG1_PERF=1` | where the time goes |

The test runner needs `gamescope`. `guard.sh` refuses to start with less than 7 GB of free memory. [How it works](../HOW-IT-WORKS.md#testing) has all the others.

## Making the installers

This needs Docker, and makes the packages for Linux and Windows in a container:

```sh
mkdir -p installer/out && installer/build.sh ./package.sh 0.2.0 out
```

The files are then in `installer/out`. The code in them is that of the last commit. To see the setup's screens in a browser without building anything:

```sh
installer/build.sh npm run build && python3 -m http.server -d installer/dist
```

and open `http://localhost:8000/?at=quality` (or `folders`, `build`, `failed`, `done`, `ready`). Its tests:

```sh
installer/build.sh cargo test --manifest-path src-tauri/Cargo.toml
```

On GitHub a tag such as `0.2.1` makes a release with all files ([release.yml](../.github/workflows/release.yml)).

## Sending a change

Small pull requests are welcome. Please:

- never add files of the 2005 game, or anything converted from them
- say where anything you add comes from, and under which licence
- run `prototype/check.sh`, and say what you tried
- know that the code is under [PolyForm Noncommercial](../LICENSE.md), and your change will be too
