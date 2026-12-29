# Installing this game (for AI assistants)

You are in the source folder of **Arabella Fairy Groove**, a finished game made with Godot 4.7.2. The person who sent you here wants to play it.
Your job is to run one script, check its last line, and tell them how to start the game. You do not need to change any file.

## Do this

1. If you only have the address and not the folder yet (about 550 MB; the short history is enough):
   `git clone --depth 1 https://github.com/VitaliyNikolaev777/arabella-fairy-groove.git`
   Without git: download `https://github.com/VitaliyNikolaev777/arabella-fairy-groove/archive/refs/heads/main.zip` and unpack it.
2. Run the script for this system from inside the folder:

   | System | Command |
   |---|---|
   | macOS 11 or newer (Apple or Intel) | `./install.sh` |
   | Linux, 64-bit Intel/AMD | `./install.sh` |
   | Steam Deck, in desktop mode | `./install.sh` |
   | Windows 10 or 11, 64-bit | `powershell -ExecutionPolicy Bypass -File install.ps1` |

3. Wait. It downloads about 1.5 GB and then works for several minutes, partly in silence. **Give the command a long timeout or run it in the background.**
4. Read the last line. `DONE: ...` says where the game is and how to start it. `FAILED: ...` says what went wrong.

The script downloads the right Godot and its export template from Godot's own GitHub releases, checks both against fixed checksums, imports the
pictures and sounds, builds the game, starts it once without a window to see that it runs, and installs it for this user. It needs **about 6 GB of
free disk space** while it works, and the game takes 0.7 GB afterwards. It never needs `sudo` or administrator rights. It does not touch a Godot that is already
installed.

## Faster, or if the building fails

`./install.sh --ready` (Windows: `install.ps1 -Ready`) downloads the finished game, about 600 MB, from the
[latest release](https://github.com/VitaliyNikolaev777/arabella-fairy-groove/releases/latest) instead of building it. The result is the same game.

## If something goes wrong

- **Run the script again first.** Finished downloads are kept, and it goes on from there.
- The details are in `build/import.log`, `build/export.log` and `build/start.log`.
- "arrived damaged" after a second try: a proxy or virus scanner is changing the download. Use another network, or ask the person.
- Not enough disk space: `--ready` needs about 3 GB instead of 6. Ask before you delete anything of theirs.
- macOS says the game "cannot be opened": this only happens to a copy that was downloaded with a browser. Right click, Open. A game installed by the script is not affected.
- Windows SmartScreen may ask once: More info, Run anyway. The game has no paid certificate.
- Linux without a graphical driver for OpenGL 3.3 cannot show the game. Nothing in this folder can change that.

## Afterwards

- Offer to free the space: `./install.sh --clean` (Windows: `-Clean`) removes the downloaded tools and build files. The installed game does not need this folder.
- **Steam Deck:** in desktop mode, in Steam: Games, Add a Non-Steam Game, tick "Arabella Fairy Groove". Then it is in the library in gaming mode. It is made for the controller.
- **To update:** `git pull`, then run the script again. Saved games are kept.
- **To remove:** `./install.sh --uninstall` (Windows: `-Uninstall`). Saved games stay in the user's data folder, in `Godot/app_userdata/Arabella Fairy Groove (Godot trial)`:
  under `~/Library/Application Support` on macOS, `~/.local/share` on Linux, `%APPDATA%` on Windows. Do not delete them unless the person asks.

## What to tell the person at the end

Where the game is, how to start it, that it opens full screen, that a controller is the best way to play, and that Settings has English, Português and 日本語.
Please do not tell them the story: the texts in `story/text` give everything away.

## Only to try it without building

With Godot 4.7.2 (exactly this version) already there: `godot --headless --path . --import`, then `godot --path .`. This runs in a window, with a
test bench on F9 that players should not use.
