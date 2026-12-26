#!/bin/sh
# Builds the window of the rescue menu and tries it on a virtual screen, in
# English and in Italian (the build of the rescue ISO does it). tools.tsv is
# in the same folder. Every text must be different in the two languages.
set -eu
flags=$(pkg-config --cflags --libs gtk+-3.0)
gcc -O2 -Wall -Wextra -Werror -o distro-rescue-gtk distro-rescue-gtk.c $flags
gcc -O1 -g -Wall -Wextra -Werror -o test-distro-rescue-gtk test-distro-rescue-gtk.c $flags
mkdir -p /usr/share/icons/hicolor/scalable/apps && cp distro-rescue.svg /usr/share/icons/hicolor/scalable/apps/
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
for name in rescue language; do
    printf '#!/bin/sh\necho %s "$@" >> "$CALLS"\n' "$name" > "$work/$name"; chmod +x "$work/$name"
done
export DISTRO_RESCUE_SHARE="$PWD" DISTRO_RESCUE="$work/rescue" DISTRO_LANGUAGE="$work/language" CALLS="$work/calls"
export GDK_BACKEND=x11 G_DEBUG=fatal-criticals NO_AT_BRIDGE=1
TOOLS=$(grep -vc "^#" tools.tsv); export TOOLS
for lang in en_US it_IT; do
    LANG=$lang.UTF-8 LC_ALL=$lang.UTF-8 TEXTS="$work/$lang" xvfb-run -a ./test-distro-rescue-gtk
    LC_ALL=C sort -u -o "$work/$lang" "$work/$lang"
done
# the same on purpose: the names of the languages, of Windows
same=$(LC_ALL=C comm -12 "$work/en_US" "$work/it_IT" | grep -vxE 'Italiano|English|Windows' || true)
[ -z "$same" ] || { echo "not translated: $same"; exit 1; }
[ "$(wc -l < "$work/it_IT")" -ge 40 ] || { echo "too few texts were seen"; exit 1; }
echo "texts: $(wc -l < "$work/en_US") and $(wc -l < "$work/it_IT"), none forgotten"
