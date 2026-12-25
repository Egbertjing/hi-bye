#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
umask 077
base="$HOME/Library/Application Support/AnyDeskWatch"
target="$HOME/Applications/Hi Bye.app"
bin="$HOME/.local/bin"
agents="$HOME/Library/LaunchAgents"
label="app.hibye.watch"
plist="$agents/$label.plist"
case "${1:-}" in
    ""|--schedule) ;;
    *) echo "Usage: bash install.sh [--schedule]"; exit 2 ;;
esac
if [[ ! -d /Applications/AnyDesk.app ]]; then
    echo "Install AnyDesk and its service first."; exit 1
fi
if [[ -e "$target" || -e "$base" || -e "$bin/adctl" || -L "$bin/adctl" || -e "$plist" ]]; then
    echo "Existing installation or conflicting path. No changes made."; exit 1
fi
tmp=$(mktemp -d)
trap 'rm -f "$tmp/HiBye"; rmdir "$tmp"' EXIT
swiftc -parse-as-library Sources/HiBye.swift Sources/Main.swift -o "$tmp/HiBye"
mkdir -p "$base" "$bin" "$target/Contents/MacOS"
install -m 700 "$tmp/HiBye" "$target/Contents/MacOS/HiBye"
cp Sources/Info.plist "$target/Contents/"
mkdir -p "$target/Contents/Resources"
cp assets/hi.svg assets/bye.svg "$target/Contents/Resources/"
codesign -s - "$target"
install -m 700 Sources/adctl "$base/adctl"
ln -s "$base/adctl" "$bin/adctl"
"$base/adctl" init
if [[ "${1:-}" == --schedule ]]; then
    mkdir -p "$agents"
    /usr/bin/python3 - "$plist" "$label" "$base/adctl" <<'PY'
import plistlib, sys
path, label, controller = sys.argv[1:]
with open(path, "xb") as output:
    plistlib.dump(dict(Label=label, ProgramArguments=[controller, "tick"],
                      StartCalendarInterval=[dict(Minute=0),dict(Minute=30)],
                      RunAtLoad=True), output)
PY
    launchctl bootstrap "gui/$(id -u)" "$plist"
    touch "$base/scheduled"
fi
open "$target"
