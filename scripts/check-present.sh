#!/bin/bash
# Fail the rootfs build if must-have paths or packages did not land.
# Style: LCOS live-build hooks 0110–0114 (grub-install, icon/theme, greeter, apps).
#
#   check-present.sh <rootfs>
#
# Prints every missing item, then exits non-zero.
# File checks are enough for a hermetic test root; package checks run only
# when <rootfs>/var/lib/dpkg/status is present.
set -euo pipefail

usage() { echo "usage: $0 <rootfs>" >&2; exit 2; }
[ $# = 1 ] || usage
R=$1
# the pinned shell commit
. "$(dirname "$0")/../config/build.conf"
[ -d "$R" ] || { echo "xx check-present: not a directory: $R" >&2; exit 2; }

# Every community app seeded into the home template (0.3). Same set as
# tools/diag/r19/media/common.sh. omarchy-local-ai is an engine with no
# .desktop (the live checks report DESKTOP_SKIP).
APPS="aether cards checkmate disktree fantasi flowtunes folio hype monologue omacalc omacut omamail omarchy-local-ai omarchy-meeting-recorder omareel omaview omawrite omazed plain signed"

missing=()
# miss <id> [detail]
miss() { local n=$1; shift; missing+=("$n${*:+ ($*)}"); }

is_exec() { [ -f "$1" ] && [ -x "$1" ]; }

# executable file (follows a symlink that resolves under the rootfs)
want_exec() {
	local rel=$1 id=${2:-$1}
	if is_exec "$R$rel"; then return 0; fi
	# usrmerge: /sbin -> usr/sbin (relative). [ -x "$R/sbin/init" ] works when
	# the symlink is well-formed; also accept the /usr/sbin twin.
	case $rel in
		/sbin/*) is_exec "$R/usr$rel" && return 0 ;;
		/usr/sbin/*) is_exec "$R/${rel#/usr}" && return 0 ;;
	esac
	miss "$id" "missing or not executable"
}

want_file() {
	local rel=$1 id=${2:-$1}
	[ -f "$R$rel" ] || miss "$id" "missing file"
}

want_dir() {
	local rel=$1 id=${2:-$1}
	[ -d "$R$rel" ] || miss "$id" "missing directory"
}

# want_grep <rel> <ere> <id>
want_grep() {
	local rel=$1 ere=$2 id=$3
	if [ ! -f "$R$rel" ]; then miss "$id" "missing file $rel"; return 0; fi
	grep -Eq "$ere" "$R$rel" || miss "$id" "no match /$ere/ in $rel"
}

# want_any_glob <glob-under-root> <id>  — at least one match
want_any_glob() {
	local glob=$1 id=$2 m
	# Manifest globs are case-insensitive (see config/appimages.manifest).
	m=$(shopt -s nocaseglob nullglob
		# shellcheck disable=SC2086
		set -- $R$glob
		if [ $# -eq 1 ] && [ ! -e "$1" ]; then exit 0; fi
		printf "%s\n" "$@")
	[ -n "$m" ] || miss "$id" "no file matches $glob"
}

want_pkg() {
	local p=$1
	[ -f "$R/var/lib/dpkg/status" ] || return 0
	local st
	st=$(dpkg-query --admindir="$R/var/lib/dpkg" -W -f '${db:Status-Status}' "$p" 2>/dev/null || true)
	[ "$st" = installed ] || miss "package $p" "status=${st:-not-installed}"
}

# --- bootloader (config/package-lists/00-base.list: grub2-common, grub-pc-bin,
# grub-efi-amd64-bin). Paths from those Debian/Devuan packages; LCOS 0110
# checks grub-install + /usr/lib/grub/i386-pc.
want_exec /usr/sbin/grub-install
want_dir  /usr/lib/grub/i386-pc
want_file /usr/lib/grub/i386-pc/normal.mod
want_dir  /usr/lib/grub/x86_64-efi
want_file /usr/lib/grub/x86_64-efi/normal.mod
want_file /usr/share/grub/themes/omaxian/theme.txt
want_file /usr/share/omaxian/grub/quirks.cfg
want_pkg  grub2-common
want_pkg  grub-pc-bin
want_pkg  grub-efi-amd64-bin

# --- Plymouth theme (omaxian-branding; set as default in s_configure)
want_file /usr/share/plymouth/themes/omaxian/omaxian.plymouth
want_file /usr/share/plymouth/themes/omaxian/omaxian.script
want_pkg  plymouth
want_pkg  omaxian-branding
ply_ok=0
if [ -f "$R/etc/plymouth/plymouthd.conf" ] && grep -Eq '^[[:space:]]*Theme[[:space:]]*=[[:space:]]*omaxian[[:space:]]*$' "$R/etc/plymouth/plymouthd.conf"; then
	ply_ok=1
fi
if [ -e "$R/usr/share/plymouth/themes/default.plymouth" ]; then
	# file, symlink, or alternative: the path or contents must name omaxian
	if grep -Fq '/usr/share/plymouth/themes/omaxian' "$R/usr/share/plymouth/themes/default.plymouth" 2>/dev/null \
		|| grep -Eq 'Name=Omaxian|Theme=omaxian' "$R/usr/share/plymouth/themes/default.plymouth" 2>/dev/null \
		|| readlink "$R/usr/share/plymouth/themes/default.plymouth" 2>/dev/null | grep -Fq omaxian; then
		ply_ok=1
	fi
fi
[ "$ply_ok" = 1 ] || miss "plymouth default theme" "Theme=omaxian not set in plymouthd.conf or default.plymouth"

# --- LightDM + Omaxian greeter (30-desktop.list + omaxian-branding)
want_exec /usr/sbin/lightdm
want_exec /usr/sbin/lightdm-gtk-greeter
want_file /etc/lightdm/lightdm.conf.d/50-omaxian.conf
want_grep /etc/lightdm/lightdm.conf.d/50-omaxian.conf '^greeter-session=lightdm-gtk-greeter' \
	"lightdm greeter-session"
want_grep /etc/lightdm/lightdm.conf.d/50-omaxian.conf '^user-session=omaxian' \
	"lightdm user-session"
want_file /etc/lightdm/lightdm-gtk-greeter.conf-omaxian
want_pkg  lightdm
want_pkg  lightdm-gtk-greeter

# --- Quickshell (Debian/Devuan package ships both names) and the Omaxian
# session / shell tree (omaxian-session 1.2.4-2).
want_exec /usr/bin/qs
want_exec /usr/bin/quickshell
want_exec /usr/bin/omaxian-session
want_file /usr/share/xsessions/omaxian.desktop
want_grep /usr/share/xsessions/omaxian.desktop '^Exec=/usr/bin/omaxian-session' \
	"omaxian.desktop Exec"
want_file /usr/share/omaxian/home-template/.local/share/omarchy/shell/shell.qml
want_file /usr/share/omaxian/home-template/.local/share/omarchy/version
want_exec /usr/bin/i3
want_pkg  quickshell
want_pkg  omaxian-session
want_pkg  i3-wm

# --- Strata, ydotool (omaxian-strata, omaxian-ydotool debs)
want_exec /usr/bin/strata
want_exec /usr/bin/ydotool
want_exec /usr/bin/ydotoold
want_pkg  omaxian-strata
want_pkg  omaxian-ydotool

# --- init, PipeWire, XLibre, fonts, installer stack (live ISO)
if is_exec "$R/sbin/init" || is_exec "$R/usr/sbin/init"; then
	:
else
	miss "/sbin/init" "missing or not executable"
fi
want_exec /usr/bin/pipewire
want_file /usr/share/fonts/truetype/jetbrains-mono-nerd/JetBrainsMonoNerdFont-Regular.ttf
want_exec /usr/bin/calamares
want_exec /usr/bin/omaxian-install
want_exec /usr/libexec/omaxian/keep-manual
want_pkg  sysvinit-core
want_pkg  eudev
want_pkg  pipewire
want_pkg  xserver-xlibre-core
want_pkg  omaxian-base
want_pkg  omaxian-fonts-nerd
want_pkg  omaxian-calamares-settings
want_pkg  calamares

# --- class "base" AppImages (s_payload copies these into the ISO)
# shellcheck source=../config/build.conf
TOP=${TOPDIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}
MANIFEST=$TOP/config/appimages.manifest
if [ -f "$MANIFEST" ]; then
	want_dir /usr/share/omaxian/payload/appimages
	while IFS=$'\t' read -r id glob _method _source class _rest || [ -n "${id:-}" ]; do
		[[ -z ${id:-} || $id == \#* ]] && continue
		[ "${class:-}" = base ] || continue
		want_any_glob "/usr/share/omaxian/payload/appimages/$glob" "payload AppImage $id (class base)"
	done < "$MANIFEST"
fi

# --- community apps in the home template (both flavors, omaxian-session)
for a in $APPS; do
	b=$a; [ "$a" != omamail ] || b=omamail-app
	want_exec "/usr/share/omaxian/home-template/.local/bin/$b"
	# omarchy-local-ai is an engine: the session seeds the binary and leaves
	# it off the menu (no .desktop).
	# omazed is a theme sync for Zed: scripts only
	[ "$a" = omarchy-local-ai ] || [ "$a" = omazed ] && continue
	want_any_glob "/usr/share/omaxian/home-template/.local/share/applications/*${a}*.desktop" \
		"desktop entry for $a"
done

# --- 0.4.3 "Tato Shippuden"
want_exec /usr/sbin/omaxian-tool
want_file /usr/share/keyrings/winehq-archive.asc
want_grep /etc/calamares/modules/netinstall.conf 'omaxian-pick:tool:wine' "installer Wine entry"
want_grep /etc/calamares/modules/netinstall.conf 'Developer Tools' "installer Developer Tools section"
# --- 0.4.4
want_file /usr/share/keyrings/githubcli-archive-keyring.gpg
want_grep /etc/calamares/modules/netinstall.conf 'omaxian-pick:tool:gh' "installer GitHub CLI entry"
want_file /etc/X11/Xsession.d/28omaxian-gtk-qt
want_file /etc/X11/Xsession.d/80omaxian-gtk-theme
want_exec /usr/share/omaxian/home-template/.local/share/omarchy/bin/omarchy-theme-set-gtk
want_pkg  synaptic
for f in /usr/bin/feh /usr/share/omaxian/home-template/.local/share/omarchy/shell/plugins/bar/widgets/SysStats.qml; do
	[ ! -e "$R$f" ] || miss "$f" "should not be shipped"
done
want_grep /usr/share/omaxian/home-template/.local/share/omarchy/bin/omarchy-theme-set 'hsetroot -cover "\$bg"' "theme background without feh"
want_file /etc/NetworkManager/conf.d/wifi-powersave-off.conf
if [ -f "$R/etc/NetworkManager/conf.d/wifi-powersave-off.conf" ]; then
	printf '%s\n' '[connection]' 'wifi.powersave = 2' \
		| cmp -s - "$R/etc/NetworkManager/conf.d/wifi-powersave-off.conf" \
		|| miss "wifi powersave conf" "contents are not exactly wifi.powersave = 2"
fi
want_file /etc/elogind/logind.conf.d/omaxian.conf
want_grep /etc/elogind/logind.conf.d/omaxian.conf '^\[Login\]$' "elogind [Login]"
want_grep /etc/elogind/logind.conf.d/omaxian.conf '^IdleAction=ignore$' "elogind IdleAction"
want_grep /etc/elogind/logind.conf.d/omaxian.conf '^HandleLidSwitchExternalPower=ignore$' "elogind lid switch"
want_grep /usr/lib/os-release 'VERSION_ID="0\.4\.4"' "os-release VERSION_ID 0.4.4"
want_grep /usr/lib/os-release 'VERSION_CODENAME=tato-shippuden' "os-release codename"
want_grep /usr/lib/os-release 'Tato Shippuden' "os-release codename spelling"
want_grep /etc/omaxian-release 'OMAXIAN_SHELL="v1\.3\.8"' "omaxian-release shell v1.3.8"
want_grep /etc/omaxian-release 'VERSION_ID="0\.4\.4"' "omaxian-release VERSION_ID"
want_exec /etc/init.d/omaxian-zram
want_file /etc/modules-load.d/omaxian-ntsync.conf
want_file /usr/lib/sysctl.d/99-omaxian-memory.conf
want_file /etc/X11/Xsession.d/27omaxian-shader-cache
want_file /etc/chromium.d/omaxian-video-decode
want_grep /usr/bin/brave-browser-stable 'OMAXIAN_VIDEO_FLAGS' "Brave video decode wrapper"
want_exec /usr/bin/rocm-smi
want_exec /usr/bin/omaxian-optional-tui
want_grep /usr/share/applications/omaxian-optional.desktop '^Exec=omaxian-optional-tui$' "Add optional apps launches the TUI"
want_file /usr/share/omaxian/flatpaks.list
if [ -f "$R/usr/share/omaxian/flatpaks.list" ] && grep -q 'com.github.neithern.g4music' "$R/usr/share/omaxian/flatpaks.list"; then
	miss "flatpak g4music" "still listed"
fi
want_grep /usr/share/calamares/branding/omaxian/branding.desc 'supportUrl:.*"https://github.com/aozora/omaxian-os"' "Calamares support link"
want_grep /usr/share/calamares/branding/omaxian/branding.desc 'knownIssuesUrl:.*"https://github.com/aozora/omaxian-os/issues"' "Calamares known-issues link"
want_grep /etc/calamares/settings.conf 'netinstall@plugins' "Calamares community plugins page"
want_file /usr/lib/x86_64-linux-gnu/calamares/modules/omaxianplugins/main.py
want_grep /usr/share/omaxian/apt-architectures 'Architectures:.*\<all\>' "apt repo publishes architecture all"
want_grep /usr/share/omaxian/prebuilt-versions '^omakeepick 0\.1\.10$' "OmaKeePick 0.1.10"
want_grep /usr/share/omaxian/prebuilt-versions '^omarchy-local-ai 0\.25\.0$' "omarchy-local-ai 0.25.0"
want_grep /usr/share/omaxian/prebuilt-versions '^disktree 1\.6\.0$' "disktree 1.6.0 host-built"
want_grep /usr/share/omaxian/prebuilt-versions '^omawrite 0\.7\.9$' "omawrite 0.7.9"
want_grep /usr/share/omaxian/prebuilt-versions '^omamail 0\.15\.2$' "omamail 0.15.2"
want_grep /usr/share/omaxian/prebuilt-versions '^apps-edd1897 ' "apps-edd1897 release"
want_grep /usr/share/omaxian/prebuilt-versions '^apps-aa86863 ' "apps-aa86863 release"
want_grep /usr/share/omaxian/prebuilt-versions '^apps-71581d4 ' "apps-71581d4 release"
want_grep /usr/share/omaxian/prebuilt-versions "shell-commit $OMAXIAN_SHELL_COMMIT" "shell commit"
want_exec /usr/share/omaxian/community-plugins/mirecad.omakeepick/bin/omakeepickd
want_grep /usr/share/omaxian/community-plugins/mirecad.omakeepick/bin/install 'pre-built omakeepickd' "OmaKeePick installer does not compile"
want_pkg heif-thumbnailer
want_pkg qt6-image-formats-plugins
# Removed packages must not be installed.
if [ -f "$R/var/lib/dpkg/status" ]; then
	for p in ymuse viewnior; do
		st=$(dpkg-query --admindir="$R/var/lib/dpkg" -W -f '${db:Status-Status}' "$p" 2>/dev/null || true)
		[ "$st" = installed ] && miss "removed package $p" "still installed"
	done
fi
# Live home template: default plugins only. Community ports live under
# /usr/share/omaxian/community-plugins and are not copied into the template.
plugdir="$R/usr/share/omaxian/home-template/.config/omarchy/plugins"
if [ -d "$plugdir" ]; then
	n=$(find "$plugdir" -mindepth 1 -maxdepth 1 -type d | wc -l)
	[ "$n" = 0 ] || miss "live community plugins" "$n enabled in the home template"
fi

# --- VoxType, preinstalled (s_voxtype)
want_exec /usr/bin/voxtype
want_exec /usr/lib/voxtype/voxtype-avx2
want_exec /usr/lib/voxtype/voxtype-baseline
want_exec /usr/bin/omaxian-voxtype-toggle
want_pkg  voxtype
want_pkg  omaxian-voxtype

# --- plugin manager and welcome window (omaxian-session)
want_exec /usr/bin/omaxian-plugins
want_exec /usr/share/omaxian/src/omaxian-plugins.sh
want_file /usr/share/omaxian/src/community-plugins/README
want_exec /usr/bin/omaxian-welcome
want_file /usr/share/omaxian/welcome/shell.qml
want_file /usr/share/omaxian/welcome/content.json
want_exec /usr/libexec/omaxian/session-extras
want_file /etc/X11/Xsession.d/39omaxian-session-extras

if [ ${#missing[@]} -gt 0 ]; then
	echo "xx check-present: rootfs is missing ${#missing[@]} required item(s):" >&2
	for i in "${missing[@]}"; do
		echo "   - $i" >&2
	done
	exit 1
fi
echo ":: check-present: rootfs has every required path/package" >&2
exit 0
