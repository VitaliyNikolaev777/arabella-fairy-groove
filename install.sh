#!/bin/bash
# Installs Arabella Fairy Groove on macOS, Linux or a Steam Deck, for the person who runs it (no sudo).
#
#   ./install.sh              download Godot, build the game from this folder, install it, check that it starts
#   ./install.sh --ready      skip the building: download the finished game from the GitHub release instead
#   ./install.sh --no-install build only; the result stays in build/
#   ./install.sh --uninstall  remove the installed game (saved games are kept)
#   ./install.sh --clean      remove the downloaded tools and build files from this folder
#
# Nothing outside this folder is touched except the installed game itself:
#   macOS  ~/Applications/Arabella Fairy Groove.app
#   Linux  ~/.local/share/arabella-fairy-groove and one entry in the applications menu
# It can be run again at any time and goes on where it stopped. The last line says DONE or FAILED.
set -u
cd "$(dirname "$0")" || exit 1
HERE=$PWD
VERSION=4.7.2
BASE=https://github.com/godotengine/godot/releases/download/$VERSION-stable
READY=https://github.com/VitaliyNikolaev777/arabella-fairy-groove/releases/latest/download
TOOLS=$HERE/.tools
BUILD=$HERE/build
SHA_TEMPLATES=ca4d71c4d7b81dfc15d1a98baa07534aa95b03fdda78a0075b06672e1648d2e5f40980c9adc28d23e1b92e732ee7bf3461997aa804af74ec2fcd7a93ccb84079

fail() { echo "FAILED: $*" >&2; exit 1; }
say() { echo "==> $*"; }

case "$(uname -s)" in
	Darwin)
		SYSTEM=mac; PRESET=Mac; TEMPLATE=macos.zip
		GODOT_ZIP=Godot_v$VERSION-stable_macos.universal.zip
		GODOT_SHA=38aa16e5bba2083941fc5b3e54be0089bd4cc35e32415f5b9fd9a8a6a7b9818255d44532ea8ef94b5aef56c4b407c2d634fa4f657e4ebe681ebbf59b7bac69ca
		GODOT=$TOOLS/Godot.app/Contents/MacOS/Godot
		READY_FILE=Arabella-Fairy-Groove-mac.zip
		RESULT="$BUILD/Arabella Fairy Groove.app"
		TARGET="$HOME/Applications/Arabella Fairy Groove.app"
		PROGRAM="Contents/MacOS/Arabella Fairy Groove" ;;
	Linux)
		[ "$(uname -m)" = x86_64 ] || fail "this game is made for 64-bit Intel/AMD Linux; this machine is $(uname -m)"
		SYSTEM=linux; PRESET="Linux and Steam Deck"; TEMPLATE=linux_release.x86_64
		GODOT_ZIP=Godot_v$VERSION-stable_linux.x86_64.zip
		GODOT_SHA=9aa00f7a605200940bce3027a567b782f49bd8e940dd06ae9e987bd65aee1b1467edd56ed84fcdcbdd44354bf613bdbb4e5d2913e925850368e150c59ed54c65
		GODOT=$TOOLS/Godot_v$VERSION-stable_linux.x86_64
		READY_FILE=arabella-fairy-groove-linux.tar.gz
		RESULT=$BUILD/arabella-fairy-groove
		TARGET=$HOME/.local/share/arabella-fairy-groove
		PROGRAM=arabella-fairy-groove.x86_64 ;;
	*) fail "on Windows run install.ps1 instead: powershell -ExecutionPolicy Bypass -File install.ps1" ;;
esac
ENTRY=$HOME/.local/share/applications/arabella-fairy-groove.desktop

READY_MADE=no; INSTALL=yes
for a in "$@"; do
	case "$a" in
		--ready) READY_MADE=yes ;;
		--no-install) INSTALL=no ;;
		--uninstall)
			rm -rf "$TARGET"; [ $SYSTEM = linux ] && rm -f "$ENTRY"
			echo "DONE: removed. Saved games are kept."; exit 0 ;;
		--clean) rm -rf "$TOOLS" "$BUILD" "$HERE/.godot"; echo "DONE: tools and build files removed."; exit 0 ;;
		-h|--help) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
		*) fail "unknown option $a (see --help)" ;;
	esac
done

for c in curl tar; do command -v $c >/dev/null || fail "'$c' is missing, please install it"; done

sum() { # <256 or 512> <file>
	if command -v "sha$1sum" >/dev/null; then "sha$1sum" "$2" | cut -d' ' -f1; else shasum -a "$1" "$2" | cut -d' ' -f1; fi
}
fetch() { # <url> <file> <sha512>
	if [ -f "$2" ] && [ "$(sum 512 "$2")" = "$3" ]; then return; fi
	say "downloading $(basename "$2")"
	curl -fL --retry 5 --retry-delay 3 -C - --progress-bar -o "$2" "$1" || { rm -f "$2"; curl -fL --retry 5 --progress-bar -o "$2" "$1" || fail "could not download $1"; }
	[ "$(sum 512 "$2")" = "$3" ] || { rm -f "$2"; fail "$(basename "$2") arrived damaged; run this again"; }
}
unpack() { # <zip> <folder> [one file in it]
	mkdir -p "$2"
	if command -v unzip >/dev/null; then unzip -oq "$1" ${3:+"$3"} -d "$2"
	elif command -v bsdtar >/dev/null; then bsdtar -xf "$1" -C "$2" ${3:+"$3"}
	elif command -v python3 >/dev/null; then python3 -I -c 'import sys,zipfile; z=zipfile.ZipFile(sys.argv[1]); z.extractall(sys.argv[2], sys.argv[3:] or None)' "$1" "$2" ${3:+"$3"}
	else fail "please install 'unzip'"; fi || fail "could not unpack $1"
}
room() { # <GB>
	local free; free=$(df -Pk "$HERE" | awk 'NR==2 {print int($4/1048576)}')
	[ "$free" -ge "$1" ] || fail "about $1 GB of free disk space are needed here, $free GB are free"
}

mkdir -p "$TOOLS" "$BUILD"; touch "$BUILD/.gdignore"
rm -rf "$RESULT"

if [ $READY_MADE = yes ]; then
	room 3
	say "downloading the finished game"
	curl -fL --retry 5 --progress-bar -o "$TOOLS/$READY_FILE" "$READY/$READY_FILE" || fail "could not download $READY/$READY_FILE"
	curl -fsL --retry 5 -o "$TOOLS/SHA256SUMS.txt" "$READY/SHA256SUMS.txt" || fail "could not download the checksums"
	grep -q "$(sum 256 "$TOOLS/$READY_FILE")  $READY_FILE" "$TOOLS/SHA256SUMS.txt" || { rm -f "$TOOLS/$READY_FILE"; fail "$READY_FILE arrived damaged; run this again"; }
	if [ $SYSTEM = mac ]; then ditto -x -k "$TOOLS/$READY_FILE" "$BUILD" || fail "could not unpack"
	else tar -xzf "$TOOLS/$READY_FILE" -C "$BUILD" || fail "could not unpack"; fi
	rm -f "$TOOLS/$READY_FILE"
else
	[ -f project.godot ] || fail "project.godot is missing: run this from the game's own folder"
	TEMPLATES=$TOOLS/editor_data/export_templates/$VERSION.stable
	if [ ! -f "$TEMPLATES/$TEMPLATE" ]; then room 6; else room 3; fi
	# 1. Godot. "._sc_" beside it keeps its settings in .tools, away from any Godot that is installed already.
	if [ ! -x "$GODOT" ]; then
		fetch "$BASE/$GODOT_ZIP" "$TOOLS/$GODOT_ZIP" $GODOT_SHA
		if [ $SYSTEM = mac ]; then ditto -x -k "$TOOLS/$GODOT_ZIP" "$TOOLS" || fail "could not unpack Godot"; else unpack "$TOOLS/$GODOT_ZIP" "$TOOLS"; fi
		chmod +x "$GODOT"; rm -f "$TOOLS/$GODOT_ZIP"
	fi
	touch "$TOOLS/._sc_"
	say "Godot $("$GODOT" --headless --version 2>/dev/null | tail -1)"
	# 2. The export template: the empty player that the game is packed into. Godot offers all of them in one file; only one is kept.
	if [ ! -f "$TEMPLATES/$TEMPLATE" ]; then
		TPZ=Godot_v$VERSION-stable_export_templates.tpz
		fetch "$BASE/$TPZ" "$TOOLS/$TPZ" $SHA_TEMPLATES
		rm -rf "$TOOLS/unpack"
		for f in version.txt "$TEMPLATE" icudt_godot.dat; do unpack "$TOOLS/$TPZ" "$TOOLS/unpack" "templates/$f"; done
		mkdir -p "$TEMPLATES"; mv -f "$TOOLS/unpack/templates/"* "$TEMPLATES/"
		rm -rf "$TOOLS/unpack" "$TOOLS/$TPZ"
	fi
	# 3. Import the pictures and sounds, then pack the game.
	say "importing pictures and sounds (a few minutes the first time)"
	"$GODOT" --headless --path "$HERE" --import > "$BUILD/import.log" 2>&1 || fail "the import stopped, see build/import.log"
	say "building the game"
	OUT=$RESULT
	if [ $SYSTEM = linux ]; then mkdir -p "$RESULT"; OUT=$RESULT/$PROGRAM; fi
	"$GODOT" --headless --path "$HERE" --export-release "$PRESET" "$OUT" > "$BUILD/export.log" 2>&1 || fail "the build stopped, see build/export.log"
	[ $SYSTEM = linux ] && cp export/icon.png "$RESULT/icon.png"
fi
[ -e "$RESULT/$PROGRAM" ] || fail "the game was not made, see the .log files in build/"
chmod +x "$RESULT/$PROGRAM"

# 4. Does it start? Without a window, for a few seconds, with a save folder of its own.
say "checking that it starts"
TRY=$(mktemp -d)
AFG_USER=$TRY "$RESULT/$PROGRAM" --headless --quit-after 300 > "$BUILD/start.log" 2>&1 || fail "the game does not start, see build/start.log"
rm -rf "$TRY"
if grep -qE "SCRIPT ERROR|Parse Error" "$BUILD/start.log"; then fail "the game starts with errors, see build/start.log"; fi

if [ $INSTALL = no ]; then echo "DONE: the game is $RESULT"; exit 0; fi

# 5. Put it in its place.
mkdir -p "$(dirname "$TARGET")"
rm -rf "$TARGET"
mv "$RESULT" "$TARGET" || fail "could not move the game to $TARGET"
if [ $SYSTEM = linux ]; then
	mkdir -p "$(dirname "$ENTRY")"
	cat > "$ENTRY" <<D
[Desktop Entry]
Type=Application
Name=Arabella Fairy Groove
Comment=Exiled to harvest, doomed to care
Exec="$TARGET/$PROGRAM"
Path=$TARGET
Icon=$TARGET/icon.png
Categories=Game;RolePlaying;
Terminal=false
D
	echo "DONE: installed. Start it from the applications menu, or with: \"$TARGET/$PROGRAM\""
else
	echo "DONE: installed. Start it from Finder, or with: open \"$TARGET\""
fi
