#!/bin/sh
# A program written in Rust is one binary with hundreds of libraries inside,
# most under MIT or Apache-2.0: who gives out the binary gives out their
# copyright and permission notices too, and the package of the program has
# only its own. This writes them next to the program, from the very source
# package the installed binary was built from:
#
#   rust-notices.sh PACKAGE SOURCES_FILE     (in the build of the image, as root)
#   rust-notices.sh --from TARBALL OUT_FILE NAME VERSION   (the part that can be tried anywhere)
#
# SOURCES_FILE is the *.sources of the repository the package comes from.
# Leaves /usr/share/licenses/PACKAGE/THIRD-PARTY-NOTICES.txt: every library
# kept in the source (vendor/), which is all that is in the binary and some
# more (the ones for other systems). A text shared by many libraries is
# written once, under their names. /usr/share/licenses and not /usr/share/doc:
# an image may leave the documentation out.
# A library with no licence file gets what its Cargo.toml declares. No
# vendor/ in the source, or no library found: an error, not an empty file.
set -eu

collect() { # collect TARBALL OUT NAME VERSION
    tarball=$1 out=$2 name=$3 version=$4
    work=$(mktemp -d)
    # Only the files that are read: licence texts and the Cargo.toml of each library.
    tar -xf "$tarball" -C "$work" --wildcards --no-wildcards-match-slash --no-same-owner --no-same-permissions \
        '*/vendor/*/Cargo.toml' '*/vendor/*/LICEN[CS]E*' '*/vendor/*/COPYING*' '*/vendor/*/NOTICE*' \
        '*/vendor/*/UNLICENSE*' '*/vendor/*/COPYRIGHT*' '*/vendor/*/license*' '*/vendor/*/copying*' 2>/dev/null || true
    vendor=$(find "$work" -maxdepth 2 -type d -name vendor | head -n 1)
    [ -n "$vendor" ] || { echo "rust-notices: no vendor/ in $tarball" >&2; rm -rf "$work"; return 1; }
    index=$work/index; : > "$index"; : > "$work/bare"
    libraries=0
    for dir in "$vendor"/*/; do
        [ -f "$dir/Cargo.toml" ] || continue
        libraries=$((libraries + 1))
        library=$(basename "$dir")
        found=0
        for file in "$dir"*; do
            [ -f "$file" ] && [ ! -L "$file" ] || continue
            case $(basename "$file") in Cargo.toml) continue ;; esac
            found=1
            echo "$(sha256sum < "$file" | cut -d' ' -f1) $library/$(basename "$file")" >> "$index"
        done
        if [ "$found" = 0 ]; then
            declared=$(sed -n 's/^license[[:space:]]*=[[:space:]]*"\(.*\)"[[:space:]]*$/\1/p' "$dir/Cargo.toml" | head -n 1)
            authors=$(awk '/^authors[[:space:]]*=/ { on = 1 } on { printf "%s", $0 } on && /\]/ { exit }' "$dir/Cargo.toml" \
                | sed 's/^authors[[:space:]]*=[[:space:]]*//' | tr -s ' ')
            echo "$library: licence \"${declared:-not declared}\"${authors:+, authors $authors}" >> "$work/bare"
        fi
    done
    [ "$libraries" -gt 0 ] || { echo "rust-notices: no library in vendor/ of $tarball" >&2; rm -rf "$work"; return 1; }
    mkdir -p "$(dirname "$out")"
    {
        echo "$name $version: the libraries built into it, and their notices"
        echo
        echo "$name is one program made of its own code and of the $libraries Rust libraries"
        echo "kept in its source package (vendor/). Not every one ends up in the program"
        echo "(some are for other systems): the list is of all of them. Each keeps its"
        echo "licence; the texts below are theirs, copied from that source package."
        echo "A text shared by several libraries is written once, under their names."
        if [ -s "$work/bare" ]; then
            echo
            echo "Libraries with no licence file of their own: what their Cargo.toml declares"
            echo "(the texts of those licences are below, with the other libraries, or in"
            echo "/usr/share/common-licenses)."
            echo
            sort "$work/bare" | sed 's/^/  /'
        fi
        for hash in $(cut -d' ' -f1 "$index" | sort -u); do
            echo
            echo "================================================================================"
            grep "^$hash " "$index" | cut -d' ' -f2- | sort | sed 's/^/  /'
            echo "--------------------------------------------------------------------------------"
            first=$(grep -m 1 "^$hash " "$index" | cut -d' ' -f2-)
            cat "$vendor/$first"
        done
    } > "$out.new"
    mv "$out.new" "$out"
    rm -rf "$work"
    echo "rust-notices: $out, $libraries libraries, $(wc -c < "$out") bytes"
}

if [ "${1:-}" = --from ]; then
    [ $# -eq 5 ] || { sed -n '2,20p' "$0" >&2; exit 2; }
    collect "$2" "$3" "$4" "$5"
    exit
fi
[ $# -eq 2 ] || { sed -n '2,20p' "$0" >&2; exit 2; }
package=$1 sources=$2
version=$(dpkg-query -W -f '${Version}' "$package")
source=$(dpkg-query -W -f '${source:Package}' "$package")
got=$(mktemp -d)
# The source side of that one repository, for this download only.
sed 's/^Types: deb$/Types: deb-src/' "$sources" > "$got/src.sources"
grep -q '^Types: deb-src$' "$got/src.sources" || { echo "rust-notices: $sources has no 'Types: deb' line" >&2; exit 1; }
apt="-o Dir::Etc::sourcelist=$got/src.sources -o Dir::Etc::sourceparts=- -o Dir::State::lists=$got/lists -o APT::Get::List-Cleanup=0"
mkdir -p "$got/lists/partial"
# shellcheck disable=SC2086
apt-get $apt update -qq
# shellcheck disable=SC2086
(cd "$got" && apt-get $apt source --download-only -qq "$source=$version")
tarball=$(find "$got" -maxdepth 1 -name "${source}_*.tar.*" | head -n 1)
[ -n "$tarball" ] || { echo "rust-notices: no source of $source $version" >&2; exit 1; }
collect "$tarball" "/usr/share/licenses/$package/THIRD-PARTY-NOTICES.txt" "$package" "$version"
rm -rf "$got"
