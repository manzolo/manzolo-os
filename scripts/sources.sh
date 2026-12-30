#!/usr/bin/env bash
# The source code of what the ISOs are made of, for the release they go to:
# most of those programs are under the GPL, and who gives out the program gives
# out its source, from the same place. Reads the lists of packages that
# scripts/iso.sh writes next to each ISO (*.packages.tsv) and downloads the
# source package of every one, at that very version: from Debian (or from
# snapshot.debian.org, when Debian has a newer one by now), and from the
# repositories of the dms profile. The lists name also the sources that are
# built into a package without being its own (Built-Using). The author's own packages are left out,
# the ones named in scripts/own-sources.tsv and no other: programs under MIT, in his public repositories.
# One source that cannot be found, and there is no archive: a release goes
# out with all its sources or does not go out.
#
#   scripts/sources.sh [LIST.packages.tsv ...]     default: those of out/*/iso/ for VERSION
#
# Leaves out/sources/<id>-<version>-sources.tar.00, .01, ... (under 2 GB each,
# the most a release of GitHub takes) and their .sha256.
# To open them:  cat <id>-<version>-sources.tar.* | tar -x
set -euo pipefail

here=$(cd "$(dirname "$0")/.." && pwd)
. "$here/distro.conf"
version=$(cat "$here/VERSION")
lists=("$@")
[[ ${#lists[@]} -gt 0 ]] || lists=("$here"/out/*/iso/*-"$version".packages.tsv)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for list in "${lists[@]}"; do
    [[ -s $list ]] || { echo "no list of packages: $list (make iso, make rescue)" >&2; exit 1; }
    cp "$list" "$work/"
done
out="$here/out/sources"
name="$DISTRO_ID-$version-sources"
mkdir -p "$out"
rm -f "$out/$name".tar.*

docker run --rm -i \
    -v "$work:/lists:ro" -v "$out:/out" -v "$here/scripts/own-sources.tsv:/own-sources.tsv:ro" \
    -v "$here/rootfs/base/apt:/apt/own:ro" -v "$here/rootfs/profiles/dms/apt:/apt/dms:ro" \
    -e NAME="$name" -e DISTRO_NAME="$DISTRO_NAME" -e VERSION="$version" \
    -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" \
    debian:13 sh -s <<'IN'
set -eu
export DEBIAN_FRONTEND=noninteractive
tab=$(printf '\t')
# Every section of Debian, binary (for the certificates below) and source.
sed -i -e 's/^Types: deb$/Types: deb deb-src/' \
       -e 's/^Components: main$/Components: main contrib non-free non-free-firmware/' /etc/apt/sources.list.d/debian.sources
apt-get update -qq
apt-get install -y -qq --no-install-recommends ca-certificates curl jq >/dev/null
# The repositories of dms, for their sources; the author's, to know which
# packages are his.
mkdir -p /etc/apt/keyrings
cp /apt/own/*.asc /apt/dms/*.asc /etc/apt/keyrings/
cp /apt/own/*.sources /etc/apt/sources.list.d/
for file in /apt/dms/*.sources; do
    sed 's/^Types: deb$/Types: deb-src/' "$file" > "/etc/apt/sources.list.d/$(basename "$file")"
done
apt-get update -qq

# An older version, from Debian's archive of everything it ever published. The
# name of a file there is its SHA-1, which is checked.
from_snapshot() { # from_snapshot SOURCE VERSION
    old=$(mktemp -d)
    escaped=$(printf %s "$2" | jq -sRr @uri)
    curl -fsSL --retry 3 --max-time 60 "https://snapshot.debian.org/mr/package/$1/$escaped/srcfiles?fileinfo=1" > "$old/list" 2>/dev/null || return 1
    jq -r '.fileinfo | to_entries[] | .key + "\t" + .value[0].name' "$old/list" > "$old/files" || return 1
    grep -q '\.dsc$' "$old/files" || return 1
    while IFS="$tab" read -r hash file; do
        case $file in */*|'') return 1 ;; esac
        curl -fsSL --retry 3 --max-time 900 -o "$old/$file" "https://snapshot.debian.org/file/$hash" || return 1
        echo "$hash  $old/$file" | sha1sum -c --quiet - || return 1
    done < "$old/files"
    while IFS="$tab" read -r hash file; do mv "$old/$file" . || return 1; done < "$old/files"
    rm -rf "$old"
}

rm -rf /out/src && mkdir /out/src && cd /out/src
cut -f3,4 /lists/*.tsv | sort -u > /tmp/sources
: > /tmp/own; : > /tmp/own.txt; : > /tmp/missing; : > /tmp/old
while IFS="$tab" read -r source version; do
    if apt-get source --download-only -qq "$source=$version" >/dev/null 2>&1; then
        :
    elif row=$(grep -v '^#' /own-sources.tsv | grep "^$source$tab"); then
        # Left out by name (own-sources.tsv), never because of where it was found.
        echo "$row" | { IFS="$tab" read -r _ licence repository revision
            echo "$source $version" >> /tmp/own
            echo "$source $version: $licence; $repository ($(echo "$revision" | sed "s/{}/$version/"))" >> /tmp/own.txt; }
    elif from_snapshot "$source" "$version"; then
        echo "$source $version" >> /tmp/old
    else
        echo "$source $version" >> /tmp/missing
    fi
done < /tmp/sources
if [ -s /tmp/missing ]; then
    echo "sources not found, at the version of the ISO:" >&2
    sed 's/^/  /' /tmp/missing >&2
    rm -rf /out/src
    exit 1
fi
cat > README.txt <<END
$DISTRO_NAME $VERSION: the source code of the packages of its ISOs.

Each program is here as its distributor published it (Debian 13, and the
DankLinux repositories for the shell of the dms profile), at the version that
is in the ISOs: the .dsc file of a package names its other files, and
"dpkg-source -x NAME.dsc" unpacks it. Which package comes from which source
is in the .packages.tsv file next to each ISO (package, version, source,
version of the source). The firmware of Debian's non-free-firmware section is
here as its makers give it: for most of it, without source code.

Not here: the author's own programs. Each is under the MIT licence, which
does not ask for the source to come with the program, and its source is
public, at the revision named:

$(sed 's/^/  /' /tmp/own.txt)
END
# Counted again, from the files: a source for every row, but the author's.
while IFS="$tab" read -r source version; do
    grep -qxF "$source $version" /tmp/own || [ -s "${source}_${version#*:}.dsc" ] || { echo "no .dsc of $source $version" >&2; exit 1; }
done < /tmp/sources
count=$(ls ./*.dsc | wc -l)
size=$(du -sh . | cut -f1)
cd /out
tar -cf - --remove-files src | split -b 1900M -d - "$NAME.tar."
sha256sum "$NAME".tar.[0-9]* > "$NAME.tar.sha256"
chown "$HOST_UID:$HOST_GID" "$NAME".tar.*
echo "sources: $count source packages, $size; $(wc -l < /tmp/old) of them from snapshot.debian.org; $(wc -l < /tmp/own) of the author's own left out"
IN
ls -lh "$out"
