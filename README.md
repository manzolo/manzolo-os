# Manzolo OS

A small personal Linux that starts fast and carries only what it needs, on
**Debian 13, Ubuntu 26.04 or Arch**: the same desktop, a different base. And
the notes on how it is made, so that you can make your own.

![The desktop with the terminal](docs/screenshots/dms-terminal.png)

A personal project, still on its way to 1.0. Now at **0.13.10**; until 0.11
it was called Manzolo Distro, and its packages still are.

## Try it

**Download** a live ISO from the
[releases](https://github.com/manzolo/manzolo-os/releases/latest), write it
to a USB stick or put it on a Ventoy disk. Nothing touches the PC until you
choose "Install to disk", which erases the whole disk you pick. The ISOs
stand on Debian; Secure Boot must be off.

It is niri with DankMaterialShell, the one in the picture: 1.9 GB on disk,
ready about 10 s after the kernel starts (in QEMU). It needs working 3D
graphics; where there is none (an old video card, a virtual machine without
3D) a simple desktop takes its place: a wallpaper, the programs under the
right button.

Until 0.12 there were two more ISOs, `shell` (a console) and `desktop`
(labwc, the light one). They are no longer built for the releases: the rescue
ISO has a console and a desktop without 3D. Their profiles are still in the
tree (`make build PROFILE=shell`), and are no longer tried at every release.

**For a PC that does not start** there is a second ISO, `manzolo-rescue`:
the `dms` desktop with the tools to look at disks, copy them, enter an
installed system, get files back. It leaves the disks alone until you choose,
speaks Italian and English, and works without 3D, or with no desktop at all.
[How it is made](docs/HOWTO.md#the-rescue-iso).

![The menu of the rescue ISO](docs/screenshots/rescue.png)

**Ubuntu and Arch** are for the `dms` profile, as a disk file for Ventoy
that you build yourself; they are younger, and
[some things differ](docs/HOWTO.md#debian-ubuntu-or-arch-underneath).

**See it** in [pictures, step by step](docs/TOUR.md), or being installed in
an 83 s video, in
[English](https://github.com/manzolo/manzolo-os/releases/download/videos-2/manzolo-distro-install.en.mp4)
or [Italian](https://github.com/manzolo/manzolo-os/releases/download/videos-2/manzolo-distro-install.it.mp4)
(filmed with 0.6.3, under the old name).

## What is in it

- One look from the boot screen to the programs, with two themes, orange and
  indigo.
- The author's [Manzolo Commander](https://github.com/manzolo/manzolo-commander),
  a two-panel file manager, and
  [Manzolo Notepad](https://github.com/manzolo/manzolo-notepad) and
  [Manzolo System Info](https://github.com/manzolo/manzolo-sysinfo) (what
  the PC is made of), in the graphical profiles.
- Printers, scanners, Bluetooth, a firewall. On Debian and Ubuntu the
  security updates go in on their own; Arch is updated by hand.
- A way back when something breaks: a guide (`distro-help`), and on Debian
  a recovery mode and `distro-install --repair` from the stick.

## Build it

You need Linux with Docker, QEMU and `/dev/kvm`. Nothing is installed on
your PC.

    make build PROFILE=dms              # the system
    make run PROFILE=dms                # start it in QEMU
    make iso PROFILE=dms                # a live ISO
    make vhd PROFILE=dms BASE=arch      # a disk file for Ventoy (or ubuntu, debian)
    make rescue                         # a live ISO with the tools to repair a PC

`make help` lists the rest. Name, user, language and keyboard are in
`distro.conf`; everything else is explained in **[docs/HOWTO.md](docs/HOWTO.md)**.

## License

MIT, see [LICENSE](LICENSE). It covers the files in this repository: the
scripts, the settings, the look. The packages installed in the image keep
their own licenses.

### What is in the ISOs

An ISO is made of other people's programs: the packages of Debian 13, the
shell of `dms` (niri, DankMaterialShell, Quickshell and what they need, from
the DankLinux repositories) and the author's own tools. Each has its own
licence, mostly the GNU GPL and LGPL, MIT, BSD, Apache and Mozilla ones: in a
running system it is in `/usr/share/doc/<package>/copyright`, and
`LICENSES.txt` in the root of the ISO says the same without starting it.

**Not all of it is free software.** The firmware of video cards, Wi-Fi and
sound, and the corrections of the processors, come from Debian's
`non-free-firmware` section: they may be given to others, but most have no
source code. The rescue ISO also has `hfsprogs` (for the disks of a Mac), from
`non-free`.

**The source code** is in every release, next to the ISOs:

| File | What it is |
|---|---|
| `manzolo-<profile>-<version>.packages.tsv` | every package of that ISO: name, version, the source package it was built from and its version (more than one row where other sources are built into it, as for the kernel) |
| `manzolo-<version>-sources.tar.00`, `.01`, ... | the source packages of both ISOs, at those versions, as Debian and DankLinux published them (about 4 GB) |

    sha256sum -c manzolo-*-sources.tar.sha256
    cat manzolo-*-sources.tar.[0-9]* | tar -x

The author's own packages are not in that archive: they are under MIT, and
their source is public
([BashCollection](https://github.com/manzolo/BashCollection),
[Manzolo Commander](https://github.com/manzolo/manzolo-commander),
[Manzolo Notepad](https://github.com/manzolo/manzolo-notepad),
[Manzolo System Info](https://github.com/manzolo/manzolo-sysinfo), this
repository). The Action that makes the ISOs downloads the sources too
(`scripts/sources.sh`), and without all of them there is no release.

Manzolo OS is a personal project: it is not affiliated with Debian, Ubuntu,
Arch Linux or any of the projects it is built on, and their names belong to
their owners. It comes with no warranty.

The GTK theme (`Distro`, `Distro-Indigo`) is not MIT: the build makes it from
Adwaita, the theme inside GTK, by changing its colours, and it stays under
GTK's licence, the GNU LGPL.

### The wallpaper and the icon

The wallpaper (`rootfs/branding/wallpaper.jpg`) is an AI-generated picture
(OpenAI's image tool, in Codex) made from a family photo of the author as a
child, the same used in [Manzolo PE](https://github.com/manzolo/manzolo-pe);
the icon (`rootfs/branding/icon.png`) shows the same portrait. The photo was
taken by a member of his family and is used here with the family's agreement.
Whatever
rights the author holds in them are offered under the MIT licence; it is not a
licence to the depicted person's identity. Replace the files to use your own.
