#!/bin/bash
# Hermetic tests for scripts/check-present.sh: a fake root with every required
# path must pass; removing one path must fail and name it; VoxType
# are not required on base.
set -u
cd "$(dirname "$0")/.." || exit
pass=0; fail=0
ok() { echo "ok   $*"; pass=$((pass+1)); }
bad() { echo "FAIL $*"; fail=$((fail+1)); }

CHK=scripts/check-present.sh
bash -n "$CHK" && ok "bash -n check-present.sh" || bad "bash -n check-present.sh"

# Minimal "installed" stanza for dpkg-query --admindir
pkg_st() { printf 'Package: %s\nStatus: install ok installed\nVersion: 1\n\n' "$1"; }

# Plant every path check-present.sh requires for the given flavor.
# $1 = dest root
populate() {
	local R=$1
	mkdir -p "$R/var/lib/dpkg/updates" "$R/var/lib/dpkg/info" "$R/var/lib/dpkg/triggers"
	: > "$R/var/lib/dpkg/available"
	: > "$R/var/lib/dpkg/status"
	install_bin() { mkdir -p "$R$(dirname "$1")"; printf '#!/bin/sh\nexit 0\n' > "$R$1"; chmod +x "$R$1"; }
	install_f() { mkdir -p "$R$(dirname "$1")"; echo "${2:-x}" > "$R$1"; }
	install_bin /usr/sbin/grub-install
	install_f /usr/lib/grub/i386-pc/normal.mod
	install_f /usr/lib/grub/x86_64-efi/normal.mod
	install_f /usr/share/grub/themes/omaxian/theme.txt
	install_f /usr/share/omaxian/grub/quirks.cfg
	install_f /usr/share/plymouth/themes/omaxian/omaxian.plymouth
	install_f /usr/share/plymouth/themes/omaxian/omaxian.script
	install_f /etc/plymouth/plymouthd.conf $' [Daemon]\nTheme=omaxian\n'
	# Theme= line must be at the start of the line (see the check's ERE)
	printf 'Theme=omaxian\n' > "$R/etc/plymouth/plymouthd.conf"
	install_bin /usr/sbin/lightdm
	install_bin /usr/sbin/lightdm-gtk-greeter
	install_f /etc/lightdm/lightdm.conf.d/50-omaxian.conf $'greeter-session=lightdm-gtk-greeter\nuser-session=omaxian\n'
	install_f /etc/lightdm/lightdm-gtk-greeter.conf-omaxian
	install_bin /usr/bin/qs
	install_bin /usr/bin/quickshell
	install_bin /usr/bin/omaxian-session
	install_f /usr/share/xsessions/omaxian.desktop $'Exec=/usr/bin/omaxian-session\n'
	install_f /usr/share/omaxian/home-template/.local/share/omarchy/shell/shell.qml
	install_f /usr/share/omaxian/home-template/.local/share/omarchy/version v1.2.4
	install_bin /usr/bin/i3
	install_bin /usr/bin/strata
	install_bin /usr/bin/ydotool
	install_bin /usr/bin/ydotoold
	install_bin /sbin/init
	install_bin /usr/bin/pipewire
	install_f /usr/share/fonts/truetype/jetbrains-mono-nerd/JetBrainsMonoNerdFont-Regular.ttf
	install_bin /usr/bin/calamares
	install_bin /usr/bin/omaxian-install
	install_bin /usr/libexec/omaxian/keep-manual
	install_f /etc/NetworkManager/conf.d/wifi-powersave-off.conf "$(printf '%s\n' '[connection]' 'wifi.powersave = 2')"
	install_f /etc/elogind/logind.conf.d/omaxian.conf "$(printf '%s\n' '[Login]' 'IdleAction=ignore' 'HandleLidSwitchExternalPower=ignore')"
	install_f /usr/lib/os-release "$(printf '%s\n' 'VERSION_ID="0.4.4"' 'VERSION_CODENAME=tato-shippuden' 'VERSION="0.4.4 (Tato Shippuden)"')"
	install_f /etc/omaxian-release "$(printf '%s\n' 'OMAXIAN_SHELL="v1.3.8"' 'VERSION_ID="0.4.4"')"
	install_bin /usr/bin/omaxian-optional-tui
	install_f /usr/share/applications/omaxian-optional.desktop 'Exec=omaxian-optional-tui'
	install_f /usr/share/omaxian/flatpaks.list 'us.zoom.Zoom'
	install_f /usr/share/calamares/branding/omaxian/branding.desc 'supportUrl:          "https://github.com/aozora/omaxian-os"
knownIssuesUrl:      "https://github.com/aozora/omaxian-os/issues"'
	install_f /etc/calamares/settings.conf 'netinstall@plugins'
	install_f /usr/lib/x86_64-linux-gnu/calamares/modules/omaxianplugins/main.py 'x'
	install_f /usr/share/omaxian/apt-architectures 'Architectures: amd64 all'
	install_f /usr/share/omaxian/prebuilt-versions "$(printf '%s\n' 'omakeepick 0.1.10' 'omarchy-local-ai 0.25.0' 'omawrite 0.7.9' 'omamail 0.15.2' 'disktree 1.6.0' 'apps-edd1897 checkmate fantasi flowtunes folio omarchy-local-ai omawrite' 'apps-aa86863 omareel' 'apps-71581d4 omarchy-meeting-recorder' "shell-commit $(. config/build.conf; echo "$OMAXIAN_SHELL_COMMIT")")"
	install_bin /etc/init.d/omaxian-zram
	install_bin /usr/sbin/omaxian-tool
	install_f /usr/share/keyrings/winehq-archive.asc 'key'
	install_f /usr/share/keyrings/githubcli-archive-keyring.gpg 'key'
	install_f /etc/X11/Xsession.d/28omaxian-gtk-qt
	install_f /etc/X11/Xsession.d/80omaxian-gtk-theme
	install_bin /usr/share/omaxian/home-template/.local/share/omarchy/bin/omarchy-theme-set-gtk
	install_f /etc/calamares/modules/netinstall.conf "$(printf '%s\n' 'omaxian-pick:tool:wine' 'omaxian-pick:tool:gh' 'Developer Tools')"
	install_f /usr/share/omaxian/home-template/.local/share/omarchy/bin/omarchy-theme-set 'hsetroot -cover "$bg"'
	install_f /etc/modules-load.d/omaxian-ntsync.conf
	install_f /usr/lib/sysctl.d/99-omaxian-memory.conf
	install_f /etc/X11/Xsession.d/27omaxian-shader-cache
	install_f /etc/chromium.d/omaxian-video-decode
	install_f /usr/bin/brave-browser-stable 'OMAXIAN_VIDEO_FLAGS'
	install_bin /usr/bin/rocm-smi
	install_bin /usr/share/omaxian/community-plugins/mirecad.omakeepick/bin/omakeepickd
	install_f /usr/share/omaxian/community-plugins/mirecad.omakeepick/bin/install 'pre-built omakeepickd'
	install_f /usr/share/omaxian/payload/appimages/DesktopEditors-x86_64.AppImage
	local a
	for a in aether cards checkmate disktree fantasi flowtunes folio hype monologue omacalc omacut omamail omarchy-local-ai omarchy-meeting-recorder omareel omaview omawrite omazed plain signed; do
		b=$a; [ "$a" != omamail ] || b=omamail-app
		install_bin /usr/share/omaxian/home-template/.local/bin/$b
		install_f /usr/share/omaxian/home-template/.local/share/applications/${a}.desktop
	done
	for a in /usr/bin/voxtype /usr/lib/voxtype/voxtype-avx2 /usr/lib/voxtype/voxtype-baseline \
		/usr/bin/omaxian-voxtype-toggle /usr/bin/omaxian-plugins /usr/share/omaxian/src/omaxian-plugins.sh \
		/usr/bin/omaxian-welcome /usr/libexec/omaxian/session-extras; do
		install_bin "$a"
	done
	for a in /usr/share/omaxian/src/community-plugins/README /usr/share/omaxian/welcome/shell.qml \
		/usr/share/omaxian/welcome/content.json /etc/X11/Xsession.d/39omaxian-session-extras; do
		install_f "$a"
	done
	local p
	for p in grub2-common grub-pc-bin grub-efi-amd64-bin plymouth omaxian-branding \
		lightdm lightdm-gtk-greeter quickshell omaxian-session i3-wm \
		synaptic omaxian-strata omaxian-ydotool sysvinit-core eudev pipewire \
		xserver-xlibre-core omaxian-base omaxian-fonts-nerd \
		omaxian-calamares-settings calamares heif-thumbnailer qt6-image-formats-plugins \
		voxtype omaxian-voxtype; do
		pkg_st "$p" >> "$R/var/lib/dpkg/status"
	done
}

T=$(mktemp -d); trap 'rm -rf "$T"' EXIT

populate "$T/base"
if bash "$CHK" "$T/base" >"$T/base.out" 2>"$T/base.err"; then
	ok "populated root passes"
else
	bad "populated root failed: $(cat "$T/base.err")"
fi

# the removed flavor argument is refused
bash "$CHK" "$T/base" full >/dev/null 2>&1; [ $? = 2 ] && ok "flavor argument refused (one ISO)" || bad "flavor argument accepted"

# missing grub-install is named and fails
rm -f "$T/base/usr/sbin/grub-install"
if bash "$CHK" "$T/base" >"$T/miss.out" 2>"$T/miss.err"; then
	bad "check passed after removing grub-install"
else
	grep -Fq '/usr/sbin/grub-install' "$T/miss.err" \
		&& ok "missing grub-install is named in the error" \
		|| bad "error did not name grub-install: $(cat "$T/miss.err")"
fi

# restore grub-install, drop a BIOS GRUB module
install -D /dev/null "$T/base/usr/sbin/grub-install"; chmod +x "$T/base/usr/sbin/grub-install"
rm -f "$T/base/usr/lib/grub/i386-pc/normal.mod"
if bash "$CHK" "$T/base" >"$T/mod.out" 2>"$T/mod.err"; then
	bad "check passed after removing i386-pc/normal.mod"
else
	grep -Fq '/usr/lib/grub/i386-pc/normal.mod' "$T/mod.err" \
		&& ok "missing BIOS GRUB module is named" \
		|| bad "error did not name i386-pc/normal.mod: $(cat "$T/mod.err")"
fi

# qs missing
install -D /dev/null "$T/base/usr/lib/grub/i386-pc/normal.mod"
rm -f "$T/base/usr/bin/qs"
if bash "$CHK" "$T/base" >"$T/qs.out" 2>"$T/qs.err"; then
	bad "check passed after removing qs"
else
	grep -Fq '/usr/bin/qs' "$T/qs.err" \
		&& ok "missing qs is named" \
		|| bad "error did not name qs: $(cat "$T/qs.err")"
fi

# VoxType is preinstalled: its absence fails
populate "$T/vx"
rm -f "$T/vx/usr/lib/voxtype/voxtype-avx2"
if bash "$CHK" "$T/vx" >"$T/vx.out" 2>"$T/vx.err"; then
	bad "check passed without the VoxType binary"
else
	grep -q 'voxtype-avx2' "$T/vx.err" && ok "missing VoxType binary is named" || bad "voxtype error unclear: $(cat "$T/vx.err")"
fi

# wrong greeter session
populate "$T/g"
printf 'greeter-session=something-else\nuser-session=omaxian\n' > "$T/g/etc/lightdm/lightdm.conf.d/50-omaxian.conf"
if bash "$CHK" "$T/g" >"$T/g.out" 2>"$T/g.err"; then
	bad "check passed with a wrong greeter-session"
else
	grep -q 'greeter-session' "$T/g.err" \
		&& ok "wrong greeter-session is reported" \
		|| bad "error did not mention greeter-session: $(cat "$T/g.err")"
fi

# missing package in dpkg status
populate "$T/p2"
python3 - "$T/p2/var/lib/dpkg/status" <<'PY'
import sys, pathlib
text = pathlib.Path(sys.argv[1]).read_text()
parts = text.split("\n\n")
keep = [p for p in parts if not p.startswith("Package: quickshell\n")]
pathlib.Path(sys.argv[1]).write_text("\n\n".join(keep).rstrip()+"\n")
PY
if bash "$CHK" "$T/p2" >"$T/pk.out" 2>"$T/pk.err"; then
	bad "check passed with quickshell not installed in dpkg"
else
	grep -q 'package quickshell' "$T/pk.err" \
		&& ok "missing dpkg package quickshell is named" \
		|| bad "error did not name package quickshell: $(cat "$T/pk.err")"
fi

echo "== $pass passed, $fail failed"
[ "$fail" = 0 ]
