#!/usr/bin/env bash
# The source code of what the ISOs are made of, for the release they go to:
# most of those programs are under the GPL, and who gives out the program gives
# out its source, from the same place. Reads the lists of packages that
# scripts/iso.sh writes next to each ISO (*.packages.tsv) and downloads the
# source package of every one, at that very version: from Debian, and from the
# repositories of the dms profile. The author's own packages are left out:
# they are scripts and programs under MIT, in his public repositories.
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
    -v "$work:/lists:ro" -v "$out:/out" \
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
apt-get install -y -qq --no-install-recommends ca-certificates >/dev/null
# The repositories of dms, for their sources; the author's, to know which
# packages are his.
mkdir -p /etc/apt/keyrings
cp /apt/own/*.asc /apt/dms/*.asc /etc/apt/keyrings/
cp /apt/own/*.sources /etc/apt/sources.list.d/
for file in /apt/dms/*.sources; do
    sed 's/^Types: deb$/Types: deb-src/' "$file" > "/etc/apt/sources.list.d/$(basename "$file")"
done
own=$(sed -n 's|^URIs: *https\?://\([^/]*\).*|\1|p' /apt/own/*.sources | head -n 1)
apt-get update -qq

rm -rf /out/src && mkdir /out/src && cd /out/src
cut -f3,4 /lists/*.tsv | sort -u > /tmp/sources
: > /tmp/own; : > /tmp/missing
while IFS="$tab" read -r source version; do
    if apt-get source --download-only -qq "$source=$version" >/dev/null 2>&1; then
        :
    elif apt-cache madison "$source" | grep -qF "$own"; then
        echo "$source $version" >> /tmp/own
    else
        echo "$source $version" >> /tmp/missing
    fi
done < /tmp/sources
if [ -s /tmp/missing ]; then
    echo "sources not found, at the version of the ISO:" >&2
    sed 's/^/  /' /tmp/missing >&2
    echo "(a version that Debian has replaced is at https://snapshot.debian.org/package/NAME/VERSION/)" >&2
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
here as its makers give it: without source code.

Not here, because they are the author's own, under the MIT license, and
their source is public (https://github.com/manzolo: BashCollection,
manzolo-commander, manzolo-notepad, manzolo-os):

$(sed 's/^/  /' /tmp/own)
END
count=$(ls ./*.dsc | wc -l)
size=$(du -sh . | cut -f1)
cd /out
tar -cf - --remove-files src | split -b 1900M -d - "$NAME.tar."
sha256sum "$NAME".tar.[0-9]* > "$NAME.tar.sha256"
chown "$HOST_UID:$HOST_GID" "$NAME".tar.*
echo "sources: $count source packages, $size; $(wc -l < /tmp/own) of the author's own left out"
IN
ls -lh "$out"
