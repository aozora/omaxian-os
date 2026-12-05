#!/bin/bash
# omaxian-ydotool: built deb contents + per-user seeding (symlink, i3 line).
cd "$(dirname "$0")/.."; P=packages/omaxian-ydotool/files; n=0; f=0
ok() { echo "ok   $*"; n=$((n+1)); }; ko() { echo "FAIL $*"; f=$((f+1)); }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
grep -qx 'KERNEL=="uinput", GROUP="input", MODE="0660", TAG+="uaccess"' $P/usr/lib/udev/rules.d/60-omaxian-uinput.rules && ok "udev rule (uaccess)" || ko "udev rule"
grep -qx uinput $P/etc/modules-load.d/omaxian-uinput.conf && ok "uinput in modules-load.d" || ko "modules-load.d"
! grep -Eq '^ *- *(name: *)?input *$' packages/omaxian-calamares-settings/files/etc/calamares/modules/users.conf && ok "installer keeps users out of input" || ko "users.conf input"
! grep -Eq 'LIVE_USER_DEFAULT_GROUPS=.*\binput\b' scripts/build-rootfs.sh && ok "live user not in input" || ko "live user groups"
# upgrade from 1.0.4-2 removes regular users from input once; later upgrades do not
mkdir -p "$W/bin"
printf '#!/bin/sh\necho "input:x:105:alice,svc"\n' > "$W/bin/getent"
printf '#!/bin/sh\n[ "$2" = alice ] && echo 1000 || echo 120\n' > "$W/bin/id"
printf '#!/bin/sh\necho "$@" >> "%s/gpasswd.log"\n' "$W" > "$W/bin/gpasswd"
printf '#!/bin/sh\nexit 0\n' > "$W/bin/udevadm"; chmod +x "$W"/bin/*
PATH="$W/bin:$PATH" sh packages/omaxian-ydotool/debian/omaxian-ydotool.postinst configure 1.0.4-2 >/dev/null
[ "$(cat "$W/gpasswd.log" 2>/dev/null)" = "-d alice input" ] && ok "upgrade removes regular users only" || ko "upgrade migration"
rm -f "$W/gpasswd.log"
PATH="$W/bin:$PATH" sh packages/omaxian-ydotool/debian/omaxian-ydotool.postinst configure 1.0.4-3 >/dev/null
PATH="$W/bin:$PATH" sh packages/omaxian-ydotool/debian/omaxian-ydotool.postinst configure "" >/dev/null
[ ! -e "$W/gpasswd.log" ] && ok "no removal on fresh install or later upgrades" || ko "migration repeats"
mkdir -p "$W/h/.config/i3/config.d"
HOME=$W/h $P/usr/libexec/omaxian/ydotool-seed
[ "$(readlink "$W/h/.local/bin/ydotoold")" = /usr/bin/ydotoold ] && ok "~/.local/bin/ydotoold -> /usr/bin/ydotoold" || ko "symlink"
grep -qx 'exec --no-startup-id ~/.local/bin/ydotoold' "$W/h/.config/i3/config.d/50-ydotool.conf" && ok "i3 autostart line (exact)" || ko "i3 line"
rm "$W/h/.config/i3/config.d/50-ydotool.conf"; HOME=$W/h $P/usr/libexec/omaxian/ydotool-seed
[ ! -e "$W/h/.config/i3/config.d/50-ydotool.conf" ] && ok "deleted fragment not re-created" || ko "re-created"
mkdir -p "$W/n"; HOME=$W/n $P/usr/libexec/omaxian/ydotool-seed; [ ! -e "$W/n/.local/state/omaxian/ydotool-seeded" ] && ok "waits for the i3 config.d (home seeding)" || ko "seeded without config.d"
D=$(ls out/debs/omaxian-ydotool_*_amd64.deb 2>/dev/null | tail -1)
if [ -n "$D" ]; then
	c=$(dpkg-deb -c "$D")
	for x in ./usr/bin/ydotool ./usr/bin/ydotoold ./usr/lib/udev/rules.d/60-omaxian-uinput.rules ./etc/modules-load.d/omaxian-uinput.conf ./etc/X11/Xsession.d/36omaxian-ydotool; do grep -q " $x\$" <<<"$c" && ok "deb: $x" || ko "deb: $x"; done
	! grep -q systemd <<<"$c" && ok "deb: no systemd unit" || ko "systemd unit shipped"
	dpkg-deb -f "$D" Conflicts | grep -qw ydotool && ok "deb: conflicts/replaces Debian ydotool" || ko "conflicts"
	dpkg-deb -x "$D" "$W/x" && [ "$("$W/x/usr/bin/ydotoold" --version)" = v1.0.4 ] && ok "ydotoold --version v1.0.4" || ko "version"
fi
echo "--- $n passed, $f failed"; [ $f = 0 ]
