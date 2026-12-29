# Arabella Fairy Groove

*Exiled to harvest, doomed to care.*

![Arabella Fairy Groove](.github/images/key-art.jpg)

Found guilty of lacking empathy, Demon Empress Arabella is stripped of her throne, handed glittery wings and a crescent sickle, and exiled to Turnip
Manor until she makes four real friends. She would like it known that she is doing none of this willingly.

An action JRPG and farming sim: real-time sickle combat, canals and copper pipes you lay yourself, seven places underground, and forty friendship events with four
fairy neighbours. No deadline, nothing can be missed. In English, Português (Brasil) and 日本語.

| | |
|---|---|
| ![The Manor in winter](.github/images/winter.jpg) | ![A fight in the Rootway](.github/images/underground.jpg) |

## Install it with an AI assistant

This is the way it is meant to be done. Give this to Claude Code, or to any assistant that can run commands on your computer:

> Install the game from https://github.com/VitaliyNikolaev777/arabella-fairy-groove on this computer for me. Follow its AGENTS.md, and tell me how to start it when you are done.

It fetches Godot, builds the game for your computer, installs it and checks that it starts. [AGENTS.md](AGENTS.md) is written for the assistant.

## Install it yourself

**With one command.** You need about 6 GB of free disk space while it works. The game takes 0.7 GB.

macOS, Linux, Steam Deck (desktop mode):

```
git clone --depth 1 https://github.com/VitaliyNikolaev777/arabella-fairy-groove.git
cd arabella-fairy-groove
./install.sh
```

Windows 10 or 11, in PowerShell:

```
git clone --depth 1 https://github.com/VitaliyNikolaev777/arabella-fairy-groove.git
cd arabella-fairy-groove
powershell -ExecutionPolicy Bypass -File install.ps1
```

**Without building anything:** take the finished game for your system from the [latest release](https://github.com/VitaliyNikolaev777/arabella-fairy-groove/releases/latest), and unpack it.
The game has no paid certificate, so the first time macOS wants a right click and Open, and Windows wants More info and Run anyway.

To update, `git pull` and run the script again. To remove the game, `./install.sh --uninstall` or `install.ps1 -Uninstall`. Saved games are kept both times.

## Controls

A controller is the best way to play, and everything works on one. All of it can be changed in Settings.

| Action | Gamepad / Steam Deck | Keyboard |
|---|---|---|
| Move | Left stick or d-pad | WASD or arrows |
| Talk, open, confirm | A | E |
| Use the tool in hand (hold: a wide swing) | X | J |
| Hop | B | K |
| Brace | L2 | L |
| Demon Flare, when Wrath is full | Y | F |
| Bond skill of the fairy beside you | R1 + Y | R |
| Eat from the lunch basket | R2 | G |
| Next dish | View | T |
| Companion | R3 | V |
| Change tool | L1 / R1 | Tab / Q, or 1 to 9 |
| Menu | Menu | Esc |

## About it

Made with [Godot](https://godotengine.org) 4.7.2. Every picture, sound and line of dialogue was made with generative tools, and directed, chosen, corrected and placed by a person. The code was written with AI
assistance. Nothing is generated while you play. The Portuguese and Japanese texts have not been checked by a native speaker yet.

You are welcome to download the game and play it. The game, its story, pictures, music and code are © Vitalii Nikolaev, all rights reserved. Godot and the fonts Alegreya and Noto Serif JP have
their own free licences, in [licences](licences).
