#!/usr/bin/env python3
"""The rescue ISO in QEMU, on a PC with disks that must stay as they are.

  rescue-test.py ISO OUT-DIR [MODE...]

First it makes the disks: a partition with a file and a swap one, two halves
of a RAID 1 and a volume group (the last two are made by the ISO itself).
Then one start for each MODE, all of them without one:
  3d        UEFI, a video card with 3D: the desktop is niri
  no-3d     UEFI, no 3D: niri cannot start, and labwc must take its place
  safe      UEFI, the "safe graphics" entry of the boot menu (no driver for
            the screen in the kernel: labwc inside Xorg)
  safe-bios the same on a BIOS
  memory, memory-bios  the test of the memory: its blue screen
  english   the entry in English of the boot menu, no 3D
  text      the "text only" entry, on a BIOS: no desktop, the menu on the console
Checks, each time: the right desktop with its menu open, no failed unit, the
tools answer, nothing of the disks is mounted, assembled or used for swap;
after the power off the disks are the same, byte for byte. A picture of the
screen of each goes to OUT-DIR. Exit 1 if a check fails.
"""
import hashlib
import os
import pty
import re
import select
import shutil
import socket
import subprocess
import sys
import tempfile
import threading
import time

iso, out = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
modes = sys.argv[3:] or ["3d", "no-3d", "safe", "safe-bios", "text", "english", "memory", "memory-bios"]
os.makedirs(out, exist_ok=True)
work = tempfile.mkdtemp(prefix="rescue-test-", dir=out)
DISKS = ["plain", "raid1", "raid2", "lvm"]
failures = 0
lock = threading.Lock()


def check(mode, ok, what, detail=""):
    global failures
    with lock:
        print("%s %-9s %s%s" % ("ok   " if ok else "FAIL ", mode, what, "" if ok else ": " + detail), flush=True)
        failures += not ok


def sh(command):
    subprocess.run(["bash", "-ec", command], check=True, cwd=work, stdout=subprocess.DEVNULL)


def digest(name):
    with open(os.path.join(work, name + ".img"), "rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


class Machine:
    def __init__(self, mode, script, bios=False, gl=False, menu_ups=None):
        self.dir = os.path.join(work, mode)
        os.makedirs(self.dir)
        self.mon = os.path.join(self.dir, "mon")
        self.seen = b""
        with open(os.path.join(self.dir, "script"), "w") as f:
            f.write(script)
        sh("truncate -s 64K %s/script; truncate -s 64M %s/result" % (self.dir, self.dir))
        qemu = ["qemu-system-x86_64", "-machine", "q35,accel=kvm", "-cpu", "host", "-smp", "2", "-m", "3072"]
        if not bios:
            shutil.copy("/usr/share/OVMF/OVMF_VARS_4M.fd", self.dir + "/vars.fd")
            qemu += ["-drive", "if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd",
                     "-drive", "if=pflash,format=raw,file=" + self.dir + "/vars.fd"]
        qemu += ["-vga", "none", "-device", "virtio-vga-gl", "-display", "egl-headless"] if gl else \
                ["-vga", "std", "-display", "none"]
        qemu += ["-cdrom", iso, "-boot", "d", "-nic", "user,model=virtio-net-pci", "-no-reboot",
                 "-monitor", "unix:%s,server,nowait" % self.mon, "-serial", "stdio", "-device", "ahci,id=ahci2"]
        self.english = mode == "english"
        for n, disk in enumerate(DISKS):
            path = os.path.join(work, disk + ".img")
            qemu += ["-drive", "file=%s,format=raw,if=none,id=d%d" % (path, n),
                     "-device", "ide-hd,bus=ahci2.%d,drive=d%d,serial=%s" % (n, n, disk)]
        for name in ("script", "result"):
            qemu += ["-drive", "file=%s/%s,format=raw,if=none,id=%s" % (self.dir, name, name),
                     "-device", "virtio-blk-pci,drive=%s,serial=%s" % (name, name)]
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            os.execvp(qemu[0], qemu)
        if menu_ups is not None:
            self.choose(menu_ups)

    def hmp(self, line, pause=0.2):
        s = socket.socket(socket.AF_UNIX)
        s.connect(self.mon)
        s.settimeout(0.3)
        s.sendall((line + "\n").encode())
        time.sleep(pause)
        s.close()

    def choose(self, ups):
        """An entry of GRUB, counted from the last: "end" can be pressed before the menu is there."""
        time.sleep(1)
        for _ in range(16):
            self.hmp("sendkey end")
            time.sleep(0.3)
        for _ in range(ups):
            self.hmp("sendkey up", 0.4)
        self.hmp("sendkey ret")
        if self.english:    # the first entry of the submenu
            time.sleep(1.5)
            self.hmp("sendkey ret")

    def wait(self, marker, timeout):
        start, end = len(self.seen), time.time() + timeout
        while time.time() < end:
            if marker in self.seen[start:]:
                return True
            if select.select([self.fd], [], [], 0.5)[0]:
                try:
                    self.seen += os.read(self.fd, 65536)
                except OSError:
                    return marker in self.seen[start:]
        return False

    def run(self, timeout):
        """The script, as the user on the serial console; its answers by name."""
        if not self.wait(b"$ ", 150):
            return None
        time.sleep(3)
        os.write(self.fd, b"sudo cat /dev/disk/by-id/virtio-script | tr -d '\\0' > /tmp/s; bash /tmp/s 2>/tmp/err; echo RUN-\"\"DONE\n")
        if not self.wait(b"RUN-DONE", timeout):
            return None
        text = self.seen.decode(errors="replace").replace("\r", "")
        # the first line has the terminal's own codes before it
        return dict(re.findall(r"^(?:\x1b\[\S*?[a-z])*@@ (\w+)=(.*)$", text, re.M))

    def off(self):
        os.write(self.fd, b"sudo poweroff\n")
        end = time.time() + 60
        while time.time() < end:
            self.wait(b"\0never\0", 1)
            if os.waitpid(self.pid, os.WNOHANG)[0] == self.pid:
                return True
        os.kill(self.pid, 9)
        return False


MAKE = r"""
d() { readlink -f /dev/disk/by-id/ata-*_$1; }
sudo mdadm --create /dev/md0 --run --level=1 --metadata=1.2 --raid-devices=2 --assume-clean $(d raid1) $(d raid2) >/dev/null
sudo mkfs.ext4 -q -L RAID /dev/md0; sudo mdadm --stop /dev/md0
sudo vgcreate -q old $(d lvm) >/dev/null && sudo lvcreate -q -n root -L 100M old >/dev/null && sudo mkfs.ext4 -q -L LVM /dev/old/root
sudo vgchange -an old >/dev/null; sudo sync
echo "@@ made=$(sudo blkid -o value -s TYPE $(d raid1) $(d lvm) | tr '\n' ' ')"
"""

LOOK = r"""
export XDG_RUNTIME_DIR=/run/user/$(id -u) WAYLAND_DISPLAY=wayland-0
menus() { echo $(( $(pgrep -fc '[w]hiptail --title') + $(pgrep -fc '^distro-rescue-gt[k]') )); }
words() { for p in $(pgrep -f '^distro-rescue-gt[k]') $(pgrep -f '[w]hiptail --title'); do tr '\0' '\n' < /proc/$p/environ | sed -n 's/^LANG=//p'; break; done; }
for _ in $(seq 60); do [ -e /tmp/desktop-ready ] && break; pgrep -x whiptail >/dev/null && break; sleep 1; done
sleep 12
echo "@@ desktop=$(for d in niri labwc; do pgrep -x $d >/dev/null && echo $d; done | tr '\n' ' ')$(pgrep -x Xorg >/dev/null && echo 'in Xorg ')"
echo "@@ menu=$(menus)"
echo "@@ state=$(systemctl is-system-running) $(systemctl --failed --plain --no-legend | cut -d' ' -f1 | tr '\n' ' ')"
echo "@@ user=$(systemctl --user --failed --plain --no-legend | cut -d' ' -f1 | tr '\n' ' ')"
disks=$(for s in plain raid1 raid2 lvm; do readlink -f /dev/disk/by-id/ata-*_$s; done)
echo "@@ disks=$(echo $disks | wc -w)"
echo "@@ used=$(lsblk -nro NAME,TYPE,MOUNTPOINTS $disks | awk '$2 != "disk" && ($2 != "part" || $3 != "")' | tr '\n' ' ')$(grep -v -e zram -e Filename /proc/swaps | tr '\n' ' ')"
bad=""
for t in mchroot manzolo-disk-clone vm-disk-manager usb-boot-test manzolo-app; do $t --version >/dev/null 2>&1 || bad="$bad $t"; done
for t in ssh-manager share-manager; do $t list >/dev/null 2>&1 || $t --help >/dev/null 2>&1 || bad="$bad $t"; done
for t in gparted testdisk photorec ddrescue smartctl chntpw dislocker memtester partclone.ntfs fsarchiver nmtui; do sudo sh -c "command -v $t" >/dev/null || bad="$bad $t"; done
command -v manzolo-disks >/dev/null || bad="$bad manzolo-disks"
command -v manzolo-cooling >/dev/null || bad="$bad manzolo-cooling"
[ "$(manzolo-sysinfo --version)" = "manzolo-sysinfo $(dpkg-query -W -f='${Version}' manzolo-sysinfo)" ] && manzolo-sysinfo --report | grep -q . || bad="$bad manzolo-sysinfo"
manzolo-dialog --functions | grep -q . || bad="$bad manzolo-dialog"
printf '%s\n' '#!/bin/sh' 'echo "$@" > /tmp/asked' 'exit 1' > /tmp/dialog; chmod +x /tmp/dialog
distro-rescue --list | grep -q '^manzolo-sysinfo-text' && sudo env MANZOLO_SYSINFO_DIALOG=/tmp/dialog manzolo-sysinfo --text && grep -qE 'Save report|Salva rapporto' /tmp/asked || bad="$bad manzolo-sysinfo-text"
echo "@@ tools=$bad"
echo "@@ size=$(wlr-randr 2>/dev/null | sed -n 's/^ *\([0-9x]*\) px.*current.*/\1/p') $(sed -n 's/^[A-Z]:\([0-9]*x[0-9]*\).*/\1/p' /sys/class/graphics/fb0/modes)"
echo "@@ asks=$(mchroot 2>&1 | tail -n 1)"
echo "@@ listed=$(sudo -n manzolo-disk-clone --list 2>/dev/null | awk -F'\t' '$1 == "disk"' | grep -c -F "$(printf '%s\n' $disks)")"
echo "@@ pins=$(jq -r '.dockPins.dock[:4] | join(" ")' ~/.local/state/dms/session.json)"
echo "@@ smart=$(sudo distro-rescue --smart 2>/dev/null | grep -c PASSED)"
rm -rf /tmp/pic; mkdir /tmp/pic
if grep -qw distro.text /proc/cmdline; then
    :
elif pgrep -x niri >/dev/null; then
    export XDG_RUNTIME_DIR=/run/user/$(id -u); export NIRI_SOCKET=$(ls $XDG_RUNTIME_DIR/niri.*.sock | head -n 1)
    sleep 1
    echo "@@ menu=$(menus)"
    niri msg action screenshot-screen --path /tmp/pic/menu.png; sleep 2
    niri msg action spawn -- distro-rescue --window gparted; sleep 9
    niri msg action screenshot-screen --path /tmp/pic/gparted.png; sleep 2
    niri msg action spawn -- distro-rescue --window manzolo-disks; sleep 9
    niri msg action screenshot-screen --path /tmp/pic/disks.png; sleep 2
    niri msg action spawn -- distro-rescue --window manzolo-cooling; sleep 9
    niri msg action screenshot-screen --path /tmp/pic/cooling.png; sleep 2
else
    export XDG_RUNTIME_DIR=/run/user/$(id -u) WAYLAND_DISPLAY=$(basename $(ls /run/user/$(id -u)/wayland-? | head -n 1)) DISTRO_SAFE=1
    (distro-rescue --window gparted >/dev/null 2>&1 &) ; sleep 9
    (distro-rescue --window manzolo-disks >/dev/null 2>&1 &) ; sleep 9
    (distro-rescue --window manzolo-cooling >/dev/null 2>&1 &) ; sleep 9
fi
echo "@@ manzolo_cooling=$(pgrep -xc manzolo-cooling) $(ps -o user= -C manzolo-cooling | grep -vc root) $(pgrep -fc '[m]anzolo-coolingd') $(systemctl is-enabled manzolo-cooling.service 2>/dev/null) $(systemctl is-active manzolo-cooling.service 2>/dev/null)"
echo "@@ manzolo_disks=$(pgrep -xc manzolo-disks) $(ps -o user= -C manzolo-disks | grep -vc root) $(tr '\0' '\n' < /proc/$(pgrep -xo manzolo-disks)/environ | sed -n s/^MANZOLO_DISKS_LANGUAGE=//p)"
echo "@@ gparted=$(pgrep -c gpartedbin)"
if ! grep -qw distro.text /proc/cmdline; then    # QEMU under sudo, as from the menu: its window opens
    truncate -s 64M /tmp/stick.img
    (sudo DISPLAY=:0 usb-boot-test --bios --ram 256 /tmp/stick.img >/tmp/stick.out 2>&1 &); sleep 10
    echo "@@ window=$(pgrep -fc '^qemu-system.*USB Boot Test') $(grep -c 'gtk initialization failed' /tmp/stick.out)"
    sudo pkill -f '^qemu-system.*USB Boot Test'
fi
echo "@@ keyboard=$XKB_DEFAULT_LAYOUT $(sed -n 's/^XKBLAYOUT=//p' /etc/default/keyboard)"
echo "@@ speaks=$(words)"
echo "@@ ram=$(free -m | awk '/^Mem/{print $3 " MB used of " $2}')"
if pgrep -x niri >/dev/null || pgrep -x Xorg >/dev/null; then    # the other language, and the desktop again
    # the compositor only: for a tenth of a second there is also a "niri" command the desktop asks something to
    compositor() { pgrep -fx 'niri --session' || pgrep -x labwc; }
    for lang in en it en; do
        old=$(compositor)
        sudo distro-language $lang
        for _ in $(seq 40); do sleep 1; new=$(compositor); [ -n "$new" ] && [ "$new" != "$old" ] && [ -n "$(words)" ] && break; done
        sleep 3
        again="$again$(words) $(pgrep -fxc 'niri --session') $(pgrep -xc labwc) $(menus) $(systemctl --failed --plain --no-legend | cut -d' ' -f1 | tr '\n' ' ')"
        [ -n "$(words)" ] || { sudo journalctl -b --no-pager -o short-monotonic -u greetd -u distro-language-restart -t distro-session | tail -n 40; cat $XDG_RUNTIME_DIR/xorg.log | tail -n 20; break; }
    done
    sleep 3
    echo "@@ again=$again"
    if pgrep -x niri >/dev/null; then
        export NIRI_SOCKET=$(ls -t $XDG_RUNTIME_DIR/niri.*.sock | head -n 1)
        niri msg action screenshot-screen --path /tmp/pic/english.png; sleep 2
    fi
fi
cd /tmp/pic && sudo sh -c 'tar c . > /dev/disk/by-id/virtio-result'; sync
"""


def memory(mode, before):
    m = Machine(mode, "", bios=mode.endswith("bios"), menu_ups=1)
    time.sleep(12)
    picture = m.dir + "/screen.ppm"
    m.hmp("screendump " + picture, 1)
    m.hmp("screendump %s/%s.png -f png" % (out, mode), 1)
    os.kill(m.pid, 9)
    os.waitpid(m.pid, 0)
    with open(picture, "rb") as f:
        pixels = f.read().split(b"\n", 3)[3]
    blue = sum(1 for i in range(0, len(pixels) - 2, 300) if pixels[i] < 40 and pixels[i + 1] < 40 and pixels[i + 2] > 120)
    check(mode, blue > len(pixels) / 300 / 3, "the test of the memory is on the screen", "%d blue of %d" % (blue, len(pixels) // 300))
    check(mode, {d: digest(d) for d in DISKS} == before, "the disks are the same, byte for byte")


def start(mode, before):
    try:
        if mode.startswith("memory"):
            return memory(mode, before)
        m = Machine(mode, LOOK, bios=mode in ("safe-bios", "text"), gl=mode == "3d", menu_ups={"safe": 3, "safe-bios": 3, "text": 2, "english": 0}.get(mode))
        got = m.run(260)
        if mode != "3d":
            m.hmp("screendump %s/%s.png -f png" % (out, mode), 2)
        with open("%s/%s.log" % (out, mode), "wb") as f:
            f.write(m.seen)
        if got is None:
            check(mode, False, "it starts", "no answer from its console: %s/%s.log" % (out, mode))
            os.kill(m.pid, 9)
            return
        desktop = {"3d": "niri ", "no-3d": "labwc ", "english": "labwc ", "text": ""}.get(mode, "labwc in Xorg ")
        check(mode, got.get("desktop") == desktop, "the desktop is " + (desktop or "none"), got.get("desktop", ""))
        if mode.startswith("safe"):
            size = got.get("size", "").split()
            check(mode, len(size) == 2 and size[0] == size[1], "the desktop fills the screen", str(size))
        check(mode, int(got.get("menu", 0)) >= 1, "the rescue menu is open")
        check(mode, got.get("state") == "running ", "no failed unit", got.get("state", ""))
        check(mode, got.get("tools") == "", "the tools are there and answer", got.get("tools", ""))
        check(mode, got.get("asks") == "Run: sudo mchroot", "mchroot without sudo says so", got.get("asks", ""))
        if mode != "text":
            check(mode, got.get("window") == "1 0", "QEMU under sudo opens its window", got.get("window", ""))
        check(mode, got.get("disks") == "4" and got.get("used") == "", "the disks are seen and not used",
              "%s disks, used: %s" % (got.get("disks"), got.get("used")))
        check(mode, got.get("smart") == "4", "the health of the disks", got.get("smart", ""))
        english = mode == "english"
        check(mode, got.get("speaks") == ("en_US.UTF-8" if english else "it_IT.UTF-8"), "the menu speaks " + ("English" if english else "Italian"),
              got.get("speaks", ""))
        check(mode, got.get("keyboard") == ("us us" if english else "it it"), "the keyboard of that language", got.get("keyboard", ""))
        if mode in ("3d", "safe", "safe-bios"):
            want = "".join(l + (" 1 0 1 " if mode == "3d" else " 0 1 1 ") for l in ("en_US.UTF-8", "it_IT.UTF-8", "en_US.UTF-8"))
            check(mode, got.get("again") == want, "the desktop changes language, three times", got.get("again", ""))
        if mode != "text":
            check(mode, got.get("gparted") == "1", "GParted opens", got.get("gparted", ""))
            check(mode, got.get("manzolo_disks") == "1 1 " + ("en_US.UTF-8" if english else "it_IT.UTF-8"), "Manzolo Disks opens, as the user, in the language of the rescue", got.get("manzolo_disks", ""))
            check(mode, got.get("manzolo_cooling") == "1 1 0 disabled inactive", "Manzolo Cooling opens, as the user, and its regulator stays off", got.get("manzolo_cooling", ""))
        check(mode, got.get("listed") == "4", "the tool of Manzolo Disks reads the four disks", got.get("listed", ""))
        check(mode, got.get("pins") == "distro-rescue it.manzolo.Disks gparted it.manzolo.Cooling", "the dock has the rescue, the disks, GParted and the temperatures", got.get("pins", ""))
        check(mode, m.off(), "it powers off")
        print("      %-9s %s; user units failed: %s" % (mode, got.get("ram"), got.get("user") or "none"), flush=True)
        if mode == "3d":
            sh("mkdir -p pics && tar xf %s/result -C pics 2>/dev/null; for p in pics/*.png; do mv $p %s/3d-$(basename $p); done" % (m.dir, out))
        after = {d: digest(d) for d in DISKS}
        check(mode, after == before, "the disks are the same, byte for byte", ", ".join(d for d in DISKS if after[d] != before[d]))
    except Exception as e:
        check(mode, False, "the test itself", repr(e))


try:
    sh("""printf 'label: gpt\\nsize=100M,type=linux\\ntype=swap\\n' > table; truncate -s 200M plain.img raid1.img raid2.img lvm.img
          mkdir tree; echo known > tree/file; truncate -s 100M p1; truncate -s 98M p2
          PATH=$PATH:/usr/sbin:/sbin; sfdisk -q plain.img < table; mke2fs -q -t ext4 -L INSTALLED -d tree p1; mkswap p2 2>/dev/null
          dd if=p1 of=plain.img bs=1M seek=1 conv=notrunc status=none; dd if=p2 of=plain.img bs=1M seek=101 conv=notrunc status=none""")
    maker = Machine("make", MAKE, menu_ups=2)
    made = maker.run(120)
    maker.off()
    with open(out + "/make.log", "wb") as f:
        f.write(maker.seen)
    check("make", bool(made) and made.get("made") == "linux_raid_member LVM2_member ", "a RAID and a volume group to leave alone", str(made))
    before = {d: digest(d) for d in DISKS}
    # one at a time: they share the disks, and a write must show whose it is
    for mode in modes:
        start(mode, before)
finally:
    shutil.rmtree(work)
sys.exit(1 if failures else 0)
