Live ISOs of Manzolo OS (Manzolo Distro until 0.11), built by GitHub Actions from this tag: the code
you can read in the repository is what is inside.

| File | What it is |
|------|------------|
| `manzolo-dms-*.iso` | niri + DankMaterialShell; without 3D graphics, a simple desktop in its place |
| `manzolo-rescue-*.iso` | the desktop of `dms` with the tools for a PC that does not start; it is not to be installed |
| `*.packages.tsv` | the packages of each ISO: name, version, source package |
| `manzolo-*-sources.tar.00`, `.01`, ... | the source code of those packages (about 4 GB: only for who wants it) |

**How to use one.** Write it to a USB stick (`dd`, or any image writer), put
it on a Ventoy disk, or burn a DVD. It boots on BIOS and UEFI PCs (Secure
Boot off). Nothing is written to the disks of the PC: what you change lives
in RAM and is gone at power off. The second boot entry copies the whole
system to RAM, so the stick can be removed.

**The rescue ISO.** For a PC that does not start, a disk that is dying,
files deleted by mistake. A window has the tools by subject: enter an
installed Linux, copy and clone disks, partitions, health of the disks, ddrescue,
TestDisk and PhotoRec, network shares, BitLocker, the password of a Windows
account, memory and processor; Memtest86+ is in the boot menu. The disks are
not mounted, assembled or used for swap until you choose to. It starts in
Italian; English is the last entry of the boot menu, and a button in the
window. If the PC has no 3D graphics a simpler desktop takes its place, and
the boot menu has "safe graphics" and "text only".

**Installing.** In the live system, the "Install to disk" icon (in the dock; `sudo distro-install`
in a terminal) copies it to a disk of the PC: the WHOLE disk is erased, after
you confirm. It asks for a name and a password, and the installed system
starts on BIOS and UEFI (Secure Boot off) and asks for that password.

**Keep the stick.** If an installed system does not start any more, start
from the stick and run `sudo distro-install --repair`. The guide is in the
list of the programs, "When something is wrong" (`distro-help`).

**New in 0.13.10.** Manzolo Commander 0.39.1 in place of 0.37.4: a calmer look; a window to find files, by name or by what is written in them, as one types; Alt opens the menus, the Menu key opens what can be done with a file beside it, F1 shows all the keys. Manzolo System Info 0.4.0 in place of 0.3.1: each disk says its health, temperature, hours and how full its partitions are, and `sudo manzolo-sysinfo --text` draws its own pages in the terminal, with live values. Updating from 0.13.x: `sudo apt update && sudo apt full-upgrade`.

**New in 0.13.9.** Manzolo System Info 0.3.1 also works with no window: `sudo manzolo-sysinfo --text` shows the same parts in the menus of a terminal. In the rescue ISO it is "What this PC is made of, in text", under Computer, so it is there in the "text only" start too. Updating from 0.13.x: `sudo apt update && sudo apt full-upgrade`.

**New in 0.13.8.** [Manzolo System Info](https://github.com/manzolo/manzolo-sysinfo) 0.2.1, the author's new program, in the list of the programs and in the window of the rescue ISO ("What this PC is made of"): board and firmware, processor, memory slot by slot, video cards with what they are doing, disks with their health, network cards, every device, and the devices without a driver with their hardware ID to look for. It only reads. Manzolo Commander 0.37.4 in place of 0.37.3: a disk with several partitions closes into one row, and a small button unmounts it. Updating from 0.13.x: `sudo apt update && sudo apt full-upgrade` brings it, as the package of the profile recommends it.

**New in 0.13.7.** The packages of today, and Manzolo Commander 0.37.3 in place of 0.35.0: a terminal under the panels (F12); with one panel, the column at the side shows how full each disk is, keeps the partitions of a disk together under its name with a button that powers it off after asking, and has the wastebasket, which the right button empties. Nothing else changed in the system: from 0.13.6 `apt upgrade` brings the same.

**New in 0.13.6.** For the rescue ISO: "Install other tools" (`manzolo-app` 2.2.0) no longer opens on an empty list. A live system starts without the package lists, so the panel says it and offers to download them (`apt-get update`); "Refresh the lists" stays in the panel. `ssh-manager` 2.9.2 gives up after 10 seconds on a host that does not answer, where ssh alone waits two minutes in silence. A tool opened a second time from the rescue menu no longer comes with an empty terminal beside it: the terminal brought back its windows of the time before, and now each tool has one of its own (the same for the installer, the theme and the password, in the installed system). The packages of today; from 0.13.5 `apt upgrade` brings the same.

**New in 0.13.5.** The packages of today, and Manzolo Commander 0.35.0 in place of 0.33.1: large icons for the one panel (Ctrl+I), a menu on the disks with Mount, Unmount, Eject and Power Off for a USB disk, the partitions of a disk gathered under its name, dates in words. Nothing else changed in the system: from 0.13.4 `apt upgrade` brings the same.

**New in 0.13.4.** Licence notices that were missing travel with the system, in `/usr/share/licenses`: those of the Rust libraries built into niri (478 of them, taken from the source package of the very version installed: `rootfs/base/rust-notices.sh`), and the text of the MIT licence for the author's tools whose package only named it. An ISO with niri and without those notices is not made. The source archive leaves out the author's own tools by name (`scripts/own-sources.tsv`), no longer by the repository a package comes from, and its `README.txt` says where the source of each one is. Manzolo Commander 0.33.1.

**New in 0.13.3.** The ISOs and the Ventoy disks no longer carry a machine identity made while building, the same for every PC that started them: `/etc/machine-id` is empty, and each PC makes its own at the first start.

**New since 0.12.12.** (0.13.0 and 0.13.1 were made and tried, never published.) Two ISOs instead of four: `manzolo-shell` and
`manzolo-desktop` are no longer built. The rescue ISO has a console and a
desktop that needs no 3D, and now so does `dms`: on a video card that niri
cannot use (no 3D driver, or no screen for it) a simple desktop takes its
place, with a wallpaper, the programs under the right button and a note that
says why. Who installed `shell` or `desktop` keeps what they have; their
packages get no more updates. In the rescue ISO, Manzolo Disks 3.5.0 (the
disks shown as they are read, "Information" on a disk or a partition with a
double click, the size of a new partition with the mouse, partitions with no
filesystem told for what they are, packages for Fedora and Arch tried) and Manzolo Cooling 0.5.6 (a card that does not
answer no longer raises the other fans). Everywhere, Manzolo Notepad 0.25.0
(a terminal inside the window, with F4) and Manzolo Commander 0.32.1. Tried in virtual machines: an installation with
3D (niri) and without (the simple desktop), the rescue ISO in its eight ways,
and the disk files on Debian, Ubuntu and Arch.

**New since 0.12.11.** In the rescue ISO, Manzolo Disks and
`manzolo-disk-clone` 3.0.0: the window and the tool it drives now live in one
repository and carry one number, and the window asks for the tool of its own
version. Nothing changes in what they do. Before this they were tried on two
real disks: partitions of seven kinds pasted into smaller spaces and back,
and two installed systems, one UEFI and one BIOS, written on a disk, copied
on the other, put in an image and started each time. Manzolo Cooling 0.5.4:
one bar for the speed of a fan, a tab for each device of lights, the
brightness of the lights of the memory. Not yet tried from this ISO on a real
PC. The other three ISOs have nothing new of ours.

**New since 0.12.10.** In the rescue ISO, Manzolo Disks 0.6.0 and
`manzolo-disk-clone` 2.14.0: a FAT, an exFAT or an XFS partition of data can
be pasted into a free space smaller than it is. They cannot be made smaller,
so a new filesystem is made there and the files are copied into it, then
each is compared with its original; the marks hidden, system and read only
are kept, the dates of creation are not. The copy of an NTFS into a smaller
space now reads only what is in use. Tried on real disks, not yet from this
ISO on a real PC. The other three ISOs have nothing new of ours.

**New since 0.12.9.** In the rescue ISO, Manzolo Cooling 0.5.0: a page for
the lights of a Corsair Lighting Node Pro and of a Corsair Commander Pro
(effect, colours, speed, brightness), which appears only where there are
such lights; they are told by the regulator, which a rescue does not start,
so here the page only shows them. `vm-disk-manager` is 4.5.0. Tried in
virtual machines, which have no lights. The other three ISOs have nothing
new of ours.

**New since 0.12.8.** In the rescue ISO, Manzolo Cooling 0.3.0: the page
of the temperatures has a bar for each sensor, and what is warm is amber,
what is too hot is red. Under "Other hardware" a button reads the
temperature of the SATA disks, another looks for the fans of the
motherboard; they take the place of commands to type. The regulator is
still not started: a rescue is no place to drive the fans of a PC. Tried in
virtual machines, which have no sensors. The other three ISOs have nothing
new of ours.

**New since 0.12.7.** In the rescue ISO, Manzolo Cooling 0.2.0: the
temperatures of the PC by kind of thing (processor, video card, disks,
memory, board) and its fans, in the "Rescue" window under "The computer" and
in the dock. Here it only looks: its regulator, which can drive fans and
pumps, comes with it and is not started, and does not start without a
configuration somebody wrote. Manzolo Disks is 0.5.0 with
`manzolo-disk-clone` 2.13.0: a partition (ext, NTFS) is pasted in a smaller
space too. Tried in virtual machines, which have no sensors and no fans: on a
real PC the window of the temperatures was seen only on the author's. The
other three ISOs have nothing new of ours.

**New since 0.12.6: please replace that rescue ISO.** Its Manzolo Disks froze
when the language was changed from the menu, or when the menu of the right
button was open while the disks were read again. Worse, if a disk was
replaced by another that took its name while the box to choose an image was
open, the question to confirm was about the new one: now it stops and has you
choose again. Dragging a disk onto another with the mouse works. A file that
is no image, whatever its name, is refused before anything is asked. These
are Manzolo Disks 0.4.2 and `manzolo-disk-clone` 2.12.2, tried in virtual
machines with mouse and keyboard, on disks made for it. The other three
ISOs have nothing new of ours.

**New since 0.12.5.** In the rescue ISO, Manzolo Disks: a window with every
disk drawn as it is, in the "Rescue" window and in the dock. Copy a disk or a
partition and paste it on another, make an image of a disk or of one partition
and write it back, make, delete, rename and mount partitions. A disk can be pasted on a smaller one:
the partitions with data (ext, NTFS) are made smaller on the copy, never
below what they hold, and the disk that is copied is not touched. It works
through `manzolo-disk-clone` 2.12.0, which does the same in text. It is a
personal tool, as is: it writes on disks and may have faults, so have a
backup. Tried on disks made for it and in virtual machines, not on real PCs.
The other three ISOs have nothing new of ours.

**New since 0.12.3.** Nothing in the programs: the papers. Every release now
has the list of the packages of each ISO and the source code of all of them,
those built into another package included (the kernel is one: 0.12.4 had it
in a file added later). `LICENSES.txt` is in the root of each ISO, and the
package of the distro carries its licences: MIT for what is ours, the GNU
LGPL for the GTK theme, which is made from GTK's own.

**New since 0.12.2.** In the rescue ISO, `manzolo-disk-clone` 2.8.0: the image
of a disk can be written on a smaller one, when its partitions fit there. An
image of a 250 GB disk with 34 GB of partitions went on one of 50 GB, in a
virtual machine, and the system in it started. No partition is made smaller:
if they do not fit, it says so and writes nothing. And the name of an image
now ends as its format does.

**If you have the rescue ISO 0.12.1, please replace it.** Some of its tools
had serious faults: `vm-disk-manager` could detach disk images and encrypted
disks that something else was using, and `manzolo-disk-clone` could call a
copy done when it was not whole, or write over a disk that was part of a
mounted Btrfs. Since 0.12.2 they are corrected, and were tried on disks made
for it in virtual machines. Also since 0.12.2: cloning "only what is in use"
leaves out the space that is in no partition, the menus of the tools have one
style, trying a USB stick in QEMU opens its window by itself, and there is a
line for OpenVPN, for the profiles NetworkManager refuses.

The other three ISOs have nothing new of ours: they carry the packages of
today.

**New since 0.12.0.** The rescue ISO, and Manzolo Notepad 0.23.0 in the
graphical ones.

**New since 0.9.0.** The name: Manzolo Distro is now Manzolo OS, written with
its version when it starts, in the boot menu and in the login window (the
packages keep their names). In `dms`: the speed of the network in the bar,
GNOME Software with Flathub. `mcommander`, the two panels in a terminal, in
the graphical profiles. Disk files for Ventoy, which one builds oneself,
exist on Ubuntu and Arch too and ask for keyboard, name and password at the
first start.

**Known, not solved yet.** On a PC with an NVIDIA RTX 3080 the screen stays
black while the system starts, until the first window: the boot screen with
the name is not seen there (at power off it is). In a virtual machine it is.
The ISOs of this release were started only in virtual machines. The rescue
ISO 0.12.2 was started on that PC, where cloning a disk, QEMU, the Wi-Fi and
the VPN work. 0.12.6 was started there too, and showed its disks in Manzolo
Disks.

**Already installed 0.8.0 or later?** Nothing to install again: get the package of
your profile once (`shell`, `desktop` or `dms`), then `apt upgrade` does it.

    sudo apt update && sudo apt install manzolo-distro-desktop

**No password.** The live user (`manzolo`) logs in by itself and `sudo`
does not ask: a password inside a published ISO would be known to everyone.

Check the download with the `.sha256` file next to each ISO:

    sha256sum -c manzolo-dms-*.iso.sha256

**Licences and source code.** The ISOs are a Debian 13 system with other
programs added (the shell of `dms` from the DankLinux repositories, the
author's own tools), each under its own licence: mostly the GNU GPL and
LGPL, MIT, BSD. In a running system the licence of a package is in
`/usr/share/doc/<package>/copyright`; `LICENSES.txt` is in the root of each
ISO. Not all of it is free software: the firmware and the microcode come from
Debian's `non-free-firmware` section, most of it without source code, and the rescue ISO has `hfsprogs` from
`non-free`. The source code of the packages, at the version that is in the
ISOs, is in the `-sources.tar` files of this release, as Debian and DankLinux
published it. The author's own programs are not in it: they are under MIT, in
[his repositories](https://github.com/manzolo), and the `README.txt` of the archive names each one
with its version and where its source is (the list of what may be left out is
`scripts/own-sources.tsv`: nothing else is). To open the archive:

    sha256sum -c manzolo-*-sources.tar.sha256
    cat manzolo-*-sources.tar.[0-9]* | tar -x

Manzolo OS is not affiliated with Debian or with the other projects it is
built on, and comes with no warranty.

How it is made, and how to make your own: [docs/HOWTO.md](https://github.com/manzolo/manzolo-os/blob/main/docs/HOWTO.md).
