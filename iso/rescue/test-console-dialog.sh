#!/bin/sh
# console-dialog with a known menu: what dialog would be given (the build runs it).
set -eu
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
sed "s#/usr/bin/\$name#$work/real#" "$(dirname "$0")/console-dialog" > "$work/dialog"
printf '#!/bin/sh\nfor a in "$@"; do printf "[%%s]" "$a"; done\n' > "$work/real"
chmod +x "$work/dialog" "$work/real"; : > "$work/💿.iso"
try() {    # TERM, expected, arguments
    term=$1 want=$2; shift 2
    got=$(TERM=$term "$work/dialog" "$@")
    [ "$got" = "$want" ] || { echo "console-dialog: $got, not $want" >&2; exit 1; }
}
try linux '[--title][Disk Cloner][1][Virtual to Physical][6][About & Features][è + x !]' \
    --title '🚀 Disk Cloner' 1 '💾 → 🖴 Virtual to Physical' 6 'ℹ️  About & Features' 'è ✅ ❌ ⚠️'
try linux "[Link → b][$work/💿.iso][][a  b]" '🔗 Link → b' "$work/💿.iso" '' 'a  b'
try xterm-256color '[🚀 Disk → 🖴]' '🚀 Disk → 🖴'
echo "console-dialog: ok"
