#!/bin/sh
# Runs in the image of the rescue ISO, after its packages: the menu, the
# icons, the desktop without 3D, and what keeps the disks of the PC as they are.
set -eu
here=/tmp/rescue
share=/usr/share/distro/rescue

# 0. For a trial on the author's PC: packages of ours newer than the ones in
#    the repository, put in iso/rescue/local-debs/ (not in git). A release is
#    made by the Action, where that folder is not there.
if ls "$here"/local-debs/*.deb >/dev/null 2>&1; then
    dpkg -i "$here"/local-debs/*.deb
fi

# 1. The menu.
mkdir -p "$share" /etc/distro/labwc
cp -r "$here/tools.tsv" "$here/hints" "$share/"
install -m 755 "$here/distro-rescue" /usr/local/bin/distro-rescue
install -m 755 "$here/distro-language" /usr/local/sbin/distro-language
cp "$here/distro-language.service" /etc/systemd/system/
systemctl enable distro-language.service
# the two languages it can speak, whichever the distro was made with
for one in it_IT.UTF-8 en_US.UTF-8; do grep -q "^$one " /etc/locale.gen || echo "$one UTF-8" >> /etc/locale.gen; done
locale-gen >/dev/null
# Manzolo Disks is in English unless told: here it speaks the language of the rescue, from the dock too
cat > /usr/local/bin/manzolo-disks <<'WRAPPER'
#!/bin/sh
MANZOLO_DISKS_LANGUAGE=${LANG:-en}; export MANZOLO_DISKS_LANGUAGE
exec /usr/bin/manzolo-disks "$@"
WRAPPER
chmod 755 /usr/local/bin/manzolo-disks
test -x /usr/local/bin/distro-rescue-gtk
cp "$here/distro-rescue.svg" /usr/share/icons/hicolor/scalable/apps/
# every program of the menu is there, and every shell has its examples
grep -v '^#' "$share/tools.tsv" | while IFS="$(printf '\t')" read -r id _ how _ _ _ _ _ command; do
    PATH=$PATH:/usr/local/bin command -v "${command%% *}" >/dev/null || { echo "rescue: no $command" >&2; exit 1; }
    icon=$(grep "^$id	" "$share/tools.tsv" | cut -f4)
    [ -n "$(find /usr/share/icons/Adwaita -name "$icon.svg")" ] || { echo "rescue: no icon $icon" >&2; exit 1; }
    [ "$how" != shell ] || [ -s "$share/hints/$id.en" ] && { [ "$how" != shell ] || [ -s "$share/hints/$id.it" ]; } \
        || { echo "rescue: no examples for $id" >&2; exit 1; }
done

# 2. Icons: the menu, and one for each of the author's tools. The program
#    that copies the live system over a disk has no place here.
rm -f /usr/share/applications/distro-install-gtk.desktop /usr/local/bin/distro-install-gtk \
      /usr/local/bin/distro-install-launch /usr/local/sbin/distro-install /usr/share/icons/hicolor/scalable/apps/distro-install.svg
(cd /usr/share/distro-install/original && find . -type f) | while read -r f; do
    cat "/usr/share/distro-install/original/$f" > "/$f"    # in the file that is there: it is the user's
done
rm -rf /usr/share/distro-install
entry() {    # file, name, Italian name, argument, icon
    printf '%s\n' '[Desktop Entry]' 'Type=Application' "Name=$2" "Name[it]=$3" \
        "Exec=/usr/local/bin/distro-rescue --window $4" "Icon=$5" 'Terminal=false' 'Categories=System;' \
        > "/usr/share/applications/$1.desktop"
}
entry distro-rescue "Rescue" "Soccorso" "" distro-rescue
for id in mchroot manzolo-disk-clone vm-disk-manager usb-boot-test ssh-manager share-manager manzolo-app; do
    row=$(grep "^$id	" "$share/tools.tsv")
    entry "distro-rescue-$id" "$id: $(echo "$row" | cut -f5)" "$id: $(echo "$row" | cut -f6)" "$id" distro-rescue
done
# GParted's own icon asks for a password nobody has set: ours starts it.
entry gparted "GParted" "GParted" gparted gparted
test -s /usr/share/applications/it.manzolo.Disks.desktop    # the name the dock knows it by
test -s /usr/share/applications/it.manzolo.Cooling.desktop
# Manzolo Cooling only looks here: the regulator that drives fans and pumps came with it, and stays off.
if systemctl is-enabled manzolo-cooling.service 2>/dev/null | grep -qx enabled; then echo "rescue: the regulator of the fans is enabled" >&2; exit 1; fi
test ! -e /etc/manzolo-cooling.conf
for f in /etc/skel/.local/state/dms/session.json /home/*/.local/state/dms/session.json; do
    pins=$(jq '.dockPins.dock |= ["distro-rescue", "it.manzolo.Disks", "gparted", "it.manzolo.Cooling"] + .' "$f")
    printf '%s\n' "$pins" > "$f"
done
# The menu is there when the desktop is.
for f in /etc/skel/.config/niri/config.kdl /home/*/.config/niri/config.kdl; do
    printf '\n%s\n' 'spawn-at-startup "distro-rescue" "--window"' \
        'window-rule {' '    match app-id="^distro-rescue$"' '    open-maximized true' '}' >> "$f"
done
gtk-update-icon-cache -q -f /usr/share/icons/hicolor
grep -q distro-rescue /usr/share/icons/hicolor/icon-theme.cache

# 3. The desktop that needs no 3D: the one of the dms profile (its
#    distro-session), with the window of the tools and their menu.
grep -q 'labwc -C' /usr/local/bin/distro-session
cp "$here"/labwc/* /etc/distro/labwc/

# The menus of the tools (dialog, whiptail): without emoji on the console,
# which has none to draw, and in the colours of the distro everywhere.
sh "$here/test-console-dialog.sh"
for name in dialog whiptail; do install -m 755 "$here/console-dialog" "/usr/local/bin/$name"; done
cp "$here/dialogrc" /etc/dialogrc
# What the tools print, too: the console draws a space, not a diamond, for
# a character its font does not have (U+FFFD).
font=/usr/share/consolefonts/Uni2-Fixed16.psf.gz
zcat "$font" > /tmp/font.psf
psfgettable /tmp/font.psf /tmp/font.txt
sed -i -e 's/[[:space:]]U+fffd//I' -e 's/^\(0x020\t.*\)$/\1 U+fffd/' /tmp/font.txt
psfaddtable /tmp/font.psf /tmp/font.txt /tmp/font.new
psfgettable /tmp/font.new - | grep -iq '^0x020.*U+fffd' || { echo "rescue: the font of the console has not changed" >&2; exit 1; }
gzip -9nc /tmp/font.new > "$font"
setupcon --force --save-only
rm -f /tmp/font.psf /tmp/font.txt /tmp/font.new

# "Text only" in the boot menu (distro.text): the first console, which in the
# other modes is the desktop's, logs in by itself and opens the menu.
user=$(id -nu 1000)
mkdir -p /etc/systemd/system/getty@tty1.service.d
printf '%s\n' '[Service]' 'ExecStart=' "ExecStart=-/sbin/agetty --autologin $user --noclear %I \$TERM" \
    > /etc/systemd/system/getty@tty1.service.d/autologin.conf
cat > /etc/profile.d/zz-distro-rescue.sh <<'PROFILE'
if grep -qw distro.text /proc/cmdline && [ "$(tty)" = /dev/tty1 ]; then
    distro-rescue
    case "$LANG" in
        it*) echo "Il menu: distro-rescue.  Riavviare: sudo reboot.  Spegnere: sudo poweroff." ;;
        *) echo "The menu: distro-rescue.  Restart: sudo reboot.  Power off: sudo poweroff." ;;
    esac
fi
PROFILE

# 4. The disks of the PC stay as they are until somebody chooses otherwise.
#    A RAID put together by itself starts to repair, that is to write; LVM is
#    woken up by the tools that need it.
printf '%s\n' '# rescue ISO: no array is assembled by itself (mdadm --assemble --scan does it)' 'AUTO -all' \
    '# without a line that says ARRAY the initramfs gets a file of its own, and assembles them all' \
    'ARRAY <ignore> UUID=00000000:00000000:00000000:00000000' > /etc/mdadm/mdadm.conf
mkdir -p /etc/lvm
printf '%s\n' '# rescue ISO: no volume group is activated by itself (vgchange -ay does it)' \
    'global {' '    event_activation = 0' '}' 'activation {' '    auto_activation_volume_list = []' '}' > /etc/lvm/lvmlocal.conf
for unit in smartmontools.service rpcbind.service rpcbind.socket nfs-blkmap.service mdmonitor.service lm-sensors.service \
    fstrim.timer e2scrub_all.timer xfs_scrub_all.timer mdcheck_start.timer mdcheck_continue.timer mdmonitor-oneshot.timer; do
    systemctl disable "$unit" >/dev/null 2>&1 || true
done
systemctl --global disable foot-server.socket foot-server.service >/dev/null 2>&1 || true
# sudo is free here, for who has no password: so is what asks through polkit
# (Commander opening a disk of the PC).
cat > /etc/polkit-1/rules.d/50-distro-rescue.rules <<'RULE'
polkit.addRule(function(action, subject) {
    if (subject.isInGroup("sudo") && subject.local && subject.active) { return polkit.Result.YES; }
});
RULE
update-initramfs -u -k all
mkdir /tmp/initrd && (cd /tmp/initrd && unmkinitramfs "$(ls /boot/initrd.img-* | tail -n 1)" . \
    && grep -rq '^AUTO -all' --include=mdadm.conf .) || { echo "rescue: the initramfs would assemble the arrays" >&2; exit 1; }
rm -rf /tmp/initrd
