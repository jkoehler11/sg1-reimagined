# Installing

[Back to the front page](../README.md)

This is an early alpha. Keep your copy of the 2005 game: the setup only reads it, and needs it again for more missions or finer textures.

## Which file

All of them are on the [Releases page](https://github.com/jkoehler11/sg1-reimagined/releases/latest).

| File | For |
|---|---|
| `...-setup.exe` | Windows 10 and 11 |
| `...-setup-x86_64.AppImage` | any Linux with glibc 2.35 or newer |
| `...-setup-amd64.deb` | Debian, Ubuntu and what comes from them |
| `...-windows-x64.zip` | RecompLauncher on Windows; the same setup in an archive |
| `...-update-VERSION.zip` | nobody by hand: the game fetches it when it updates |
| `SHA256SUMS.txt` | the sums of all files, to check a download |

To check a download, compare its sum with the line in `SHA256SUMS.txt`. On Linux, in the folder with the downloads:

```sh
sha256sum -c SHA256SUMS.txt --ignore-missing
```

On Windows, in PowerShell:

```powershell
Get-FileHash .\AllianceReimagined-VERSION-setup.exe
```

## Starting the setup

**Windows.** The program is not signed, so SmartScreen may stop it: More info, Run anyway. The window needs Microsoft's WebView2 Runtime. Windows 11 has it; on a Windows 10 without it the setup offers to open Microsoft's page for it.

**AppImage.**

```sh
chmod +x AllianceReimagined-*-setup-x86_64.AppImage
./AllianceReimagined-*-setup-x86_64.AppImage
```

**.deb.** Install it with your package manager, then start Alliance Reimagined Setup from the application menu:

```sh
sudo apt install ./AllianceReimagined-*-setup-amd64.deb
```

## Step 1: your copy of the 2005 game

Drop the archive into the window or choose it. It can be the .7z or .zip just as it was downloaded, or a folder you unpacked yourself. The setup lists the parts it found. If one is crossed out, the copy is not whole and the build cannot go on.

Below it is the folder the new game goes to, `Games/AllianceReimagined` in your home folder unless you change it. Choose a disk with enough room.

## Step 2: textures

| | What is done | Needs Vulkan | All missions, done | While it builds |
|---|---|---|---|---|
| Quick | pictures are only enlarged | no | 23 GB | 26 GB |
| High | an AI model (Real-ESRGAN) paints every picture finer | yes | 24 GB | 32 GB |
| Full | High, and whatever is seen close up at 4096 pixels | yes | 36 GB | 53 GB |

The setup measures your processor and graphics card for a moment and then shows a time for each. You can begin with Quick and come back for High later: what is there stays, and only the rest is made.

**Keep source pictures** leaves the pictures the packed textures are made from. Updates that change textures are then faster, for 4 to 18 GB more. It is off by default.

## Step 3: missions

The start of the story is always built, because the others need its people and places: prologue, tutorial, missions 1, 2 and 5, and the Crystal Cave. Each of the others shows how much time it adds. Missions you leave out are still in the game's menu, and choosing one opens the setup to add it.

## Step 4: building

The gate's chevrons light up as it goes on, with the time that is left. That time is corrected as it learns how fast your computer really is.

- **You can use the computer.** It stays awake until the build is done.
- **You can stop, or switch it off.** What is finished stays. Start the setup again and it goes on.
- **A download that breaks off** is tried again by itself.
- **If a step fails**, the setup says which and why, with buttons for the logs and for another try. See [Troubleshooting](TROUBLESHOOTING.md#the-setup-stopped).

At the end you can put a shortcut into the menu and on the desktop.

## Adding missions or finer textures later

Start the shortcut and choose **Add missions or finer textures**, or choose **Open the setup** in the game's main menu under Options, Graphics. Only what is missing is built.

## Where things are kept

| What | Windows | Linux |
|---|---|---|
| The game | `Games\AllianceReimagined` in your user folder, or what you chose | `~/Games/AllianceReimagined`, or what you chose |
| Settings and progress | `%APPDATA%\Godot\app_userdata\Alliance Reimagined` | `~/.local/share/godot/app_userdata/Alliance Reimagined` |
| The setup's own notes | `%APPDATA%\io.github.jkoehler11.alliance-setup` | `~/.config/io.github.jkoehler11.alliance-setup` |
| Photos | `Alliance Reimagined` in your pictures folder | the same |

Under RecompLauncher, settings and progress are in the launcher's folder for the game instead.

## Uninstalling

Start the shortcut, or the setup you downloaded, and choose **Uninstall**. It shows what goes and what stays, and asks before it does anything.

| Goes | Stays |
|---|---|
| the game and everything that was built | your download of the 2005 game |
| the copy of it that the setup unpacked into the game's folder, if you gave it an archive | your photos |
| the shortcuts | settings and progress, unless you tick **Delete my settings and progress too** |
| what the setup remembered for itself | other files you put into the game's folder |

Close the game first. Then you can delete the setup you downloaded. If it came as the `.deb`, remove that package too:

```sh
sudo apt remove alliance-reimagined-setup
```

A game that RecompLauncher installed is removed in the launcher.

By hand it is just as simple: delete the game's folder, the shortcuts, and the folders under [Where things are kept](#where-things-are-kept).
