#!/bin/sh
# Runs INSIDE the tools container, after pack.sh left the finished root file
# system in /tmp/rootfs. Builds /out/<name>.iso: live/filesystem.squashfs,
# the kernel and initramfs next to it, GRUB for BIOS and UEFI.
set -eu
: "${HOST_UID:=0}"; : "${HOST_GID:=0}"
: "${DISTRO_NAME:=My Distro}"; : "${VERSION:=dev}"; : "${ISO_NAME:=distro.iso}"
root=/tmp/rootfs
tree=/tmp/iso
mkdir -p "$tree/live" "$tree/boot/grub"

kernel=$(ls "$root"/boot/vmlinuz-* | sort -V | tail -n 1)
initrd=$(ls "$root"/boot/initrd.img-* | sort -V | tail -n 1)
cp "$kernel" "$tree/live/vmlinuz"
cp "$initrd" "$tree/live/initrd.img"

# pack.sh wrote the fstab of the disk image; a live system has no such
# disk, and systemd would wait for it before giving up.
echo "# live system: the root is the medium plus a layer in RAM" > "$root/etc/fstab"

# One identity for every PC that starts the ISO: never again (see pack.sh).
if [ -s "$root/etc/machine-id" ] || [ -e "$root/var/lib/dbus/machine-id" ]; then
    echo "assemble: the system still has a machine-id" >&2
    exit 1
fi

mksquashfs "$root" "$tree/live/filesystem.squashfs" -comp xz -noappend -quiet -e boot

# console=ttyS0 first, tty0 last: the screen keeps the boot messages, and a
# serial line (the tests in QEMU) still gets a login. "splash": the boot
# screen of the graphical profiles (plymouth; Esc shows the messages), which
# without plymouth.ignore-serial-consoles would give way to ttyS0.
# The colours: a text screen has sixteen, and brown is its orange.
cat > "$tree/boot/grub/grub.cfg" <<CFG
set timeout=3
set menu_color_normal=light-gray/black
set menu_color_highlight=white/brown
menuentry "$DISTRO_NAME $VERSION (live)" {
    linux /live/vmlinuz boot=live console=ttyS0 console=tty0 quiet splash plymouth.ignore-serial-consoles
    initrd /live/initrd.img
}
menuentry "$DISTRO_NAME $VERSION (live, in RAM: the medium can be removed)" {
    linux /live/vmlinuz boot=live toram console=ttyS0 console=tty0 quiet splash plymouth.ignore-serial-consoles
    initrd /live/initrd.img
}
CFG

# The rescue ISO: a desktop that asks nothing of the video card, for a screen
# that stays black (nomodeset: the kernel keeps the picture the firmware, or
# GRUB on a BIOS, has set), the same tools with no desktop at all, and the
# test of the memory.
if [ -n "${RESCUE:-}" ]; then
    case "${DISTRO_LANG:-}" in
        it*) safe="grafica sicura, se lo schermo resta nero"; text="solo testo, senza grafica"; memory="Prova della memoria" ;;
        *) safe="safe graphics, if the screen stays black"; text="text only, no graphics"; memory="Memory test" ;;
    esac
    english="distro.lang=en distro.keyboard=us"
    cp "$root/boot/memtest86+x64.bin" "$root/boot/memtest86+x64.efi" "$tree/live/"
    cat >> "$tree/boot/grub/grub.cfg" <<CFG
menuentry "$DISTRO_NAME $VERSION ($safe)" {
    insmod all_video
    set gfxpayload=1024x768x32,1024x768,auto
    linux /live/vmlinuz boot=live nomodeset distro.safe console=ttyS0 console=tty0 quiet
    initrd /live/initrd.img
}
menuentry "$DISTRO_NAME $VERSION ($text)" {
    linux /live/vmlinuz boot=live nomodeset distro.text systemd.unit=multi-user.target console=ttyS0 console=tty0 quiet
    initrd /live/initrd.img
}
menuentry "$memory (Memtest86+)" {
    if [ "\$grub_platform" = efi ]; then chainloader /live/memtest86+x64.efi
    else linux /live/memtest86+x64.bin; fi
}
# English, with the keyboard that goes with it; the window of the rescue
# menu changes the language too, and leaves the keyboard as it is.
submenu "English (US keyboard)" {
    menuentry "$DISTRO_NAME $VERSION (live)" {
        linux /live/vmlinuz boot=live $english console=ttyS0 console=tty0 quiet splash plymouth.ignore-serial-consoles
        initrd /live/initrd.img
    }
    menuentry "$DISTRO_NAME $VERSION (live, in RAM: the medium can be removed)" {
        linux /live/vmlinuz boot=live toram $english console=ttyS0 console=tty0 quiet splash plymouth.ignore-serial-consoles
        initrd /live/initrd.img
    }
    menuentry "$DISTRO_NAME $VERSION (safe graphics, if the screen stays black)" {
        insmod all_video
        set gfxpayload=1024x768x32,1024x768,auto
        linux /live/vmlinuz boot=live nomodeset distro.safe $english console=ttyS0 console=tty0 quiet
        initrd /live/initrd.img
    }
    menuentry "$DISTRO_NAME $VERSION (text only, no graphics)" {
        linux /live/vmlinuz boot=live nomodeset distro.text systemd.unit=multi-user.target $english console=ttyS0 console=tty0 quiet
        initrd /live/initrd.img
    }
}
CFG
fi

# Whose programs these are, and where their source code is: readable without
# starting the ISO, by whoever gets it from somebody else.
nonfree=$(sed -n 's/^Section: non-free[a-z-]*\/.*/x/p' "$root/var/lib/dpkg/status" | wc -l)
cat > "$tree/LICENSES.txt" <<END
$DISTRO_NAME $VERSION

This is a Debian system with other programs added, and each program has its
own licence: mostly the GNU GPL and LGPL, MIT, BSD, Apache and Mozilla ones.
In the running system the licence of a package is in
/usr/share/doc/PACKAGE/copyright, and "dpkg -l" lists the packages.

Not all of it is free software: $nonfree packages come from Debian's non-free
sections (firmware and microcode above all). They may be given to others,
but most have no source code, or a licence with more conditions.

The source code. A published ISO has, in the same release it is downloaded
from, the list of its packages (the .packages.tsv file with its name) and the
source code of every one of them (the -sources.tar files):

    https://github.com/manzolo/manzolo-os/releases/tag/v$VERSION

What makes this system out of Debian (scripts, settings, the look) is under
the MIT license: https://github.com/manzolo/manzolo-os . The GTK theme is
made from GTK's own and keeps its licence, the GNU LGPL.

These programs come with NO WARRANTY, to the extent permitted by law.
END

label=$(echo "$DISTRO_NAME" | tr -cd 'A-Za-z0-9' | cut -c1-24 | tr a-z A-Z)
grub-mkrescue -o "/out/$ISO_NAME" "$tree" -- -volid "$label" >/dev/null 2>&1 \
    || { grub-mkrescue -o "/out/$ISO_NAME" "$tree" -- -volid "$label"; exit 1; }
chown "$HOST_UID:$HOST_GID" "/out/$ISO_NAME"
echo "iso:     $ISO_NAME, $(du -h "/out/$ISO_NAME" | cut -f1), system $(du -h "$tree/live/filesystem.squashfs" | cut -f1) compressed, boots $(basename "$kernel")"
