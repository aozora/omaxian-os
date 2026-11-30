# Shared checks for 0.4.0 "Tato Shippuden" VM tests (sourced by live.sh / check.sh).
# Needs $U (user) and $H (home). Lines are PASS/FAIL markers for the serial log.
APPS="aether cards checkmate disktree fantasi flowtunes folio hype monologue omacalc omacut omarchy-local-ai omarchy-meeting-recorder omareel omaview omawrite plain signed"
c_versions() {
	uname -r; cat /proc/cmdline
	dpkg-query -W eudev linux-image-amd64 omaxian-base omaxian-branding omaxian-firstboot omaxian-session omaxian-strata 'pipewire:amd64' quickshell sysvinit-core 2>&1
	grep -E '^(PRETTY_NAME|VERSION|VERSION_CODENAME)=' /etc/os-release
	cat /etc/omaxian-release
	grep -qx 'OMAXIAN_SHELL="v1.3.1"' /etc/omaxian-release && echo RELEASE_SHELL_PASS || echo RELEASE_SHELL_FAIL
	grep -qx 'VERSION_ID="0.4.0"' /etc/os-release && echo OS_RELEASE_040_PASS || echo OS_RELEASE_040_FAIL
	grep -qx 'VERSION_CODENAME=tato-shippuden' /etc/os-release && echo CODENAME_PASS || echo CODENAME_FAIL
	strata --version 2>&1 | head -1
}
c_noxfce() {
	local x; x=$(dpkg-query -W -f '${db:Status-Abbrev} ${Package}\n' 'xfce4*' 'thunar*' 'libxfce4ui*' 'xfdesktop*' 'xfwm4*' 'mousepad' 'ristretto' 2>/dev/null | awk '$1=="ii"{print $2}' | tr '\n' ' ')
	echo "XFCE_INSTALLED: [$x]"
	local bad; bad=$(echo "$x" | tr ' ' '\n' | grep -vxE 'xfce4-power-manager|xfce4-power-manager-data|libxfce4ui-2-0|libxfce4ui-common|libxfce4util7|libxfce4util-common|' )
	[ -z "$bad" ] && echo NOXFCE_PASS || echo "NOXFCE_FAIL $bad"
	for p in xfce4-power-manager xfconf; do dpkg-query -W -f '${db:Status-Abbrev}' $p 2>/dev/null | grep -q '^ii' && echo "DEP_PASS $p" || echo "DEP_FAIL $p"; done
	command -v thunar >/dev/null && echo THUNAR_FAIL || echo NOTHUNAR_PASS
	ls /usr/share/xsessions/
	ls /usr/share/xsessions/ | grep -qi xfce && echo XSESSION_NOXFCE_FAIL || echo XSESSION_NOXFCE_PASS
	command -v xfconf-query >/dev/null && echo XFCONF_QUERY_PASS || echo XFCONF_QUERY_FAIL
}
c_apps() {
	local a b d want have
	# pinned.sha256 (made on the host from the verified pinned tarballs): each
	# installed binary must be byte-identical to its pinned pre-built binary.
	while read -r want a; do
		have=$(sha256sum "$H/.local/bin/$a" 2>/dev/null | cut -d' ' -f1)
		[ "$have" = "$want" ] && echo "PINNED_PASS $a" || echo "PINNED_FAIL $a have=${have:-missing}"
	done < "$D/pinned.sha256"
	for a in $APPS; do
		b=$H/.local/bin/$a
		[ -x "$b" ] && echo "EXEC_PASS $a" || { echo "EXEC_FAIL $a"; continue; }
		file -L "$b" 2>/dev/null | grep -q ELF && { ldd "$b" 2>&1 | grep -q 'not found' && echo "LDD_FAIL $a $(ldd "$b" | grep 'not found' | head -3 | tr '\n' ' ')" || echo "LDD_PASS $a"; } || echo "LDD_PASS $a (script)"
		if [ "$a" = omarchy-local-ai ]; then echo "DESKTOP_SKIP $a (engine, no .desktop)"; continue; fi
		d=$(grep -l "$a" $H/.local/share/applications/*.desktop 2>/dev/null | head -1)
		[ -n "$d" ] && echo "DESKTOP_PASS $a" || echo "DESKTOP_FAIL $a"
	done
	timeout 10 su - $U -c "$H/.local/bin/disktree --version" >/dev/null 2>&1 || timeout 10 su - $U -c "$H/.local/bin/disktree --help" >/dev/null 2>&1 && echo "CLI_PASS disktree" || echo "CLI_FAIL disktree"
	timeout 10 su - $U -c "$H/.local/bin/signed --help" >/dev/null 2>&1 && echo "CLI_PASS signed" || echo "CLI_FAIL signed"
	for a in folio monologue omacalc omacut omawrite plain cards checkmate hype omaview flowtunes fantasi; do
		extra=""
		case $a in cards|checkmate|hype) extra=open ;; esac
		timeout 30 su - $U -c "QT_QPA_PLATFORM=offscreen $H/.local/bin/$a $extra" >/tmp/qml-$a.log 2>&1; rc=$?
		# 124 = still running after 30 s (window up, no QML error) -> launch OK
		if [ $rc = 124 ] && ! grep -qiE 'qrc:.*error|is not a type|module .* not installed|cannot load|non-existent property|unavailable|failed to load component|undefined symbol|error while loading' /tmp/qml-$a.log; then echo "QML_PASS $a"; else echo "QML_FAIL $a rc=$rc $(tail -3 /tmp/qml-$a.log | tr '\n' ' ')"; fi
	done
}
c_user() {
	id $U; id -nG $U | grep -qw input && echo INPUT_PASS || echo INPUT_FAIL
	ls -l /dev/uinput; su - $U -c 'test -w /dev/uinput' && echo UINPUT_WRITABLE_PASS || echo UINPUT_WRITABLE_FAIL
	pgrep -u $U -af ydotoold && echo YDOTOOLD_PASS || echo YDOTOOLD_FAIL
	pgrep -u $U -x quickshell >/dev/null || pgrep -u $U -f 'qs ' >/dev/null && echo QUICKSHELL_PASS || echo QUICKSHELL_FAIL
	for d in Desktop Documents Downloads Music Pictures Videos Templates Public; do [ -d $H/$d ] && echo "XDG_PASS $d" || echo "XDG_FAIL $d"; done
	local f=$H/.config/onlyoffice/DesktopEditors.conf
	echo "--- $f"; cat $f; stat -c '%U:%G %a' $f $H/.config/onlyoffice
	grep -qx '\[General\]' $f && grep -qx 'titlebar=system' $f && [ "$(stat -c %U $f)" = $U ] && [ "$(stat -c %U $H/.config/onlyoffice)" = $U ] && echo ONLYOFFICE_CONF_PASS || echo ONLYOFFICE_CONF_FAIL
	echo "--- mimeapps"; cat $H/.config/mimeapps.list 2>/dev/null; stat -c %U $H/.config/mimeapps.list 2>/dev/null
	echo "FM_SYSTEM: $(cat /etc/omaxian/file-manager 2>/dev/null || echo none)"
	echo "XDG_MIME_DEFAULT: $(su - $U -c 'xdg-mime query default inode/directory')"
}
c_system() {
	for s in omaxian-thermald omaxian-iio-sensor-proxy omaxian-switcheroo-control omaxian-bolt chrony open-vm-tools; do
		ls /etc/rc2.d/ | grep -q "S..$s\$" && echo "RC_PASS $s" || echo "RC_FAIL $s"; /etc/init.d/$s status 2>&1 | tail -1
	done
	sysctl kernel.unprivileged_bpf_disabled net.core.bpf_jit_harden
	ls /etc/default/grub.d/ /usr/share/omaxian/grub/ 2>&1
	[ -e /etc/grub.d/05_omaxian_quirks ] && echo GRUB_QUIRKS_SCRIPT_PASS || echo GRUB_QUIRKS_SCRIPT_MISSING
	grep -q "omaxian_quirks" /boot/grub/grub.cfg 2>/dev/null && echo GRUB_QUIRKS_IN_CFG || echo GRUB_QUIRKS_NOT_IN_CFG
	grep -rqs 'Proxy' /etc/apt/apt.conf.d/ && echo APT_CONFIG_FAIL_proxy_left || echo APT_CONFIG_PASS
	[ -z "$(dpkg --audit 2>&1)" ] && echo DPKG_AUDIT_PASS || echo DPKG_AUDIT_FAIL
	echo "DPKG_RC_COUNT $(dpkg -l | grep -c '^rc')"
	dmesg 2>/dev/null | grep -iE 'oom|segfault|call trace' | head -5
}
c_v03() {
	local p n
	for p in chezmoi rustic mygo-music omaxian-typecase xsecurelock shellcheck heif-thumbnailer qt6-image-formats-plugins slop chromium podman libwebkit2gtk-4.1-0 libqt6quick3d6 qml6-module-qtquick3d; do
		dpkg-query -W -f '${db:Status-Abbrev}' "$p" 2>/dev/null | grep -q '^ii' && echo "PKG_PASS $p" || echo "PKG_FAIL $p"
	done
	for p in vlc imv nsxiv ymuse viewnior; do
		dpkg-query -W -f '${db:Status-Abbrev}' "$p" 2>/dev/null | grep -q '^ii' && echo "REMOVED_FAIL $p" || echo "REMOVED_PASS $p"
	done
	uname -r | grep -q '^7\.' && echo KERNEL7_PASS || echo "KERNEL7_FAIL $(uname -r)"
	dpkg-query -W -f '${Version}\n' mesa-libgallium | grep -q bpo && echo MESA_BPO_PASS || echo "MESA_BPO_FAIL $(dpkg-query -W -f '${Version}' mesa-libgallium)"
	# Community plugins are opt-in. The automated install leaves the list empty,
	# so neither the live user nor that installed user has one enabled.
	n=0
	for d in /usr/share/omaxian/community-plugins/*; do
		[ -f "$d/manifest.json" ] || continue
		id=$(basename "$d")
		[ -d "$H/.config/omarchy/plugins/$id" ] && n=$((n+1))
	done
	[ "$n" = 0 ] && echo PLUGINS_DEFAULT_ONLY_PASS || echo "PLUGINS_DEFAULT_ONLY_FAIL $n"
	grep -q 'image/jpeg=omaview.desktop' "$H/.config/mimeapps.list" && echo OMAVIEW_JPEG_PASS || echo OMAVIEW_JPEG_FAIL
	grep -q 'video/mp4=omaview.desktop' "$H/.config/mimeapps.list" && echo OMAVIEW_MP4_PASS || echo OMAVIEW_MP4_FAIL
	grep -q 'audio/mpeg=mygo-music.desktop' "$H/.config/mimeapps.list" && echo MYGO_MP3_PASS || echo MYGO_MP3_FAIL
	! grep -q 'application/pdf=omaview.desktop' "$H/.config/mimeapps.list" && echo PDF_NOT_OMAVIEW_PASS || echo PDF_NOT_OMAVIEW_FAIL
	command -v typecase >/dev/null && echo TYPECASE_PASS || echo TYPECASE_FAIL
	[ -x /opt/mygo-music/mygo-music ] && echo MYGO_BIN_PASS || echo MYGO_BIN_FAIL
	command -v chezmoi >/dev/null && echo CHEZMOI_BIN_PASS || echo CHEZMOI_BIN_FAIL
	command -v rustic >/dev/null && echo RUSTIC_BIN_PASS || echo RUSTIC_BIN_FAIL
	grep -q "^$U:" /etc/subuid && grep -q "^$U:" /etc/subgid && echo SUBUID_PASS || echo SUBUID_FAIL
	strata --version 2>&1 | head -1 | grep -q 1.2.2 && echo STRATA_122_PASS || echo STRATA_122_FAIL
	echo '99988abed6c067e96e7fdc10c12a78c59193a8dff75b79bf3638ed5e2f264358  /usr/share/keyrings/omaxian-archive-keyring.pgp' | sha256sum -c --status \
		&& echo KEYRING_SHA_PASS || echo KEYRING_SHA_FAIL
	! grep -a -q 'DO NOT TRUST' /usr/share/keyrings/omaxian-archive-keyring.pgp && echo KEYRING_NOT_TEST_PASS || echo KEYRING_NOT_TEST_FAIL
	# OpenRA game content is on the full ISO only (payload/openra). A full
	# image is the one with system Flatpaks; the base image must not ship it.
	local P=/usr/share/omaxian/payload/openra g
	if [ -n "$(find /var/lib/flatpak/app -mindepth 1 -maxdepth 1 -type d 2>/dev/null | head -1)" ]; then
		for g in cnc d2k ra; do
			[ -n "$(find "$P/Content/$g" -type f 2>/dev/null | head -1)" ] && echo "OPENRA_CONTENT_PASS $g" || echo "OPENRA_CONTENT_FAIL $g"
			[ -d "$P/maps/$g" ] && echo "OPENRA_MAPS_PASS $g" || echo "OPENRA_MAPS_FAIL $g"
		done
		for g in settings.yaml logs replays player.oraid; do
			[ ! -e "$P/$g" ] && echo "OPENRA_STRIP_PASS $g" || echo "OPENRA_STRIP_FAIL $g"
		done
	else
		[ ! -e "$P" ] && echo OPENRA_BASE_ABSENT_PASS || echo OPENRA_BASE_FAIL
	fi
}
c_v040() {
	local p
	printf '%s\n' '[connection]' 'wifi.powersave = 2' | cmp -s - /etc/NetworkManager/conf.d/wifi-powersave-off.conf \
		&& echo WIFI_POWERSAVE_PASS || echo WIFI_POWERSAVE_FAIL
	grep -qx 'IdleAction=ignore' /etc/elogind/logind.conf.d/omaxian.conf \
		&& grep -qx 'HandleLidSwitchExternalPower=ignore' /etc/elogind/logind.conf.d/omaxian.conf \
		&& echo ELOGIND_PASS || echo ELOGIND_FAIL
	grep -qx 'omakeepick 0.1.10' /usr/share/omaxian/prebuilt-versions && echo OMAKEEPICK_VER_PASS || echo OMAKEEPICK_VER_FAIL
	grep -qx 'omarchy-local-ai 0.18.0' /usr/share/omaxian/prebuilt-versions && echo LOCAL_AI_VER_PASS || echo LOCAL_AI_VER_FAIL
	grep -qx 'disktree 1.5.0' /usr/share/omaxian/prebuilt-versions && echo DISKTREE_VER_PASS || echo DISKTREE_VER_FAIL
	grep -qx 'omawrite 0.7.8' /usr/share/omaxian/prebuilt-versions && echo OMAWRITE_VER_PASS || echo OMAWRITE_VER_FAIL
	grep -q 'apps-aa86863 omarchy-local-ai' /usr/share/omaxian/prebuilt-versions && echo APPS_AA86863_PASS || echo APPS_AA86863_FAIL
	grep -q '9d2364bef7c1923ae7c614511f38745ee81e4ed8' /usr/share/omaxian/prebuilt-versions && echo SHELL_COMMIT_PASS || echo SHELL_COMMIT_FAIL
	[ -x "$H/.local/bin/omarchy-local-ai" ] && echo LOCAL_AI_BIN_PASS || echo LOCAL_AI_BIN_FAIL
	[ -x "$H/.local/bin/disktree" ] && echo DISKTREE_BIN_PASS || echo DISKTREE_BIN_FAIL
	[ -x /usr/share/omaxian/community-plugins/mirecad.omakeepick/bin/omakeepickd ] \
		&& /usr/share/omaxian/community-plugins/mirecad.omakeepick/bin/omakeepickd --version 2>&1 | grep -q '0.1.10' \
		&& grep -q 'pre-built omakeepickd' /usr/share/omaxian/community-plugins/mirecad.omakeepick/bin/install \
		&& echo OMAKEEPICK_PREBUILT_PASS || echo OMAKEEPICK_PREBUILT_FAIL
	! grep -q 'com.github.neithern.g4music' /usr/share/omaxian/flatpaks.list && echo G4MUSIC_LIST_PASS || echo G4MUSIC_LIST_FAIL
	if command -v flatpak >/dev/null; then
		flatpak list --columns=application 2>/dev/null | grep -qx 'com.github.neithern.g4music' && echo G4MUSIC_INSTALLED_FAIL || echo G4MUSIC_INSTALLED_PASS
	fi
	grep -q 'Architectures:.*all' /usr/share/omaxian/apt-architectures && echo APT_ALL_ARCH_PASS || echo APT_ALL_ARCH_FAIL
	grep -q 'Architectures: amd64 all' /etc/apt/sources.list.d/omaxian.sources && echo APT_SOURCES_ALL_PASS || echo APT_SOURCES_ALL_FAIL
	# Online only: the notice this release removes. Offline, apt fails for lack of network and must not be scored as the notice.
	if curl -fsS --max-time 8 -o /dev/null https://apt.omaxian.org/ 2>/dev/null; then
		if apt-get update 2>&1 | grep -q "doesn't support architecture 'all'"; then echo APT_ALL_NOTICE_FAIL; else echo APT_ALL_NOTICE_PASS; fi
	else
		echo APT_ALL_NOTICE_SKIP_OFFLINE
	fi
	omaxian-optional-tui --self-check >/tmp/tui-self-check.out 2>&1 && echo TUI_LAUNCH_PASS || echo TUI_LAUNCH_FAIL
	[ -f /etc/calamares/settings.conf ] && grep -q 'netinstall@plugins' /etc/calamares/settings.conf && echo CALAMARES_PLUGINS_PAGE_PASS
	[ -f /usr/share/calamares/branding/omaxian/branding.desc ] \
		&& grep -q 'https://github.com/aozora/omaxian-os"' /usr/share/calamares/branding/omaxian/branding.desc \
		&& grep -q 'https://github.com/aozora/omaxian-os/issues' /usr/share/calamares/branding/omaxian/branding.desc \
		&& echo CALAMARES_LINKS_PASS
	for p in ymuse viewnior; do
		dpkg-query -W -f '${db:Status-Abbrev}' "$p" 2>/dev/null | grep -q '^ii' && echo "REMOVED_FAIL $p" || echo "REMOVED_PASS $p"
	done
}
# devtwo round 20b: exact 0.4.0 items (codename unquoted, kimageformat6, signed apt, base AppImages).
c_v040b() {
	local f n
	for f in /etc/omaxian-release /usr/lib/os-release; do
		grep -qx 'VERSION_CODENAME=tato-shippuden' $f && echo "CODENAME_UNQUOTED_PASS $f" || echo "CODENAME_UNQUOTED_FAIL $f $(grep CODENAME= $f | tr '\n' ' ')"
	done
	dpkg-query -W -f '${db:Status-Abbrev}' kimageformat6-plugins 2>/dev/null | grep -q '^ii' && echo KIMAGEFORMAT6_PASS || echo KIMAGEFORMAT6_FAIL
	dpkg-query -W -f '${Depends}' omaxian-session 2>/dev/null | grep -q kimageformat6-plugins && echo SESSION_DEP_KIMAGEFORMAT6_PASS || echo SESSION_DEP_KIMAGEFORMAT6_FAIL
	grep -q '^Signed-By: /usr/share/keyrings/omaxian-archive-keyring.pgp$' /etc/apt/sources.list.d/omaxian.sources && echo APT_SIGNED_BY_PASS || echo APT_SIGNED_BY_FAIL
	# Offline apt check: the signed 0.4.0 repo indexes (dists only) from the test media,
	# same Signed-By keyring as omaxian.sources, own sources file + lists dir.
	if [ -f "$D/aptrepo/dists/excalibur/InRelease" ]; then
		gpgv --keyring /usr/share/keyrings/omaxian-archive-keyring.pgp "$D/aptrepo/dists/excalibur/InRelease" >/tmp/r20-gpgv.log 2>&1 && echo INRELEASE_GPGV_PASS || echo "INRELEASE_GPGV_FAIL $(tail -2 /tmp/r20-gpgv.log | tr '\n' ' ')"
		local T=/tmp/r20-apt; rm -rf $T; mkdir -p $T/lists/partial
		printf 'Types: deb\nURIs: file:%s/aptrepo\nSuites: excalibur\nComponents: main\nArchitectures: amd64 all\nSigned-By: /usr/share/keyrings/omaxian-archive-keyring.pgp\n' "$D" > $T/omaxian-test.sources
		apt-get -o Dir::Etc::sourcelist=/dev/null -o Dir::Etc::sourceparts=$T -o Dir::State::lists=$T/lists -o APT::Sandbox::User=root update >$T/update.log 2>&1; n=$?
		cat $T/update.log
		if [ $n = 0 ] && ! grep -qE '^(W|E|Err):|NO_PUBKEY|not signed|doesn.t support architecture' $T/update.log && ls $T/lists | grep -q 'binary-all_Packages'; then echo APT_UPDATE_VERIFY_PASS; else echo "APT_UPDATE_VERIFY_FAIL rc=$n"; fi
	else
		echo APT_UPDATE_VERIFY_FAIL no-aptrepo-on-media
	fi
	n=$(ls /usr/share/omaxian/payload/appimages 2>/dev/null | wc -l)
	# base image only; the full image's payload is checked in c_full
	if [ ! -d /usr/share/omaxian/payload/openra ]; then ls /usr/share/omaxian/payload/appimages 2>/dev/null | grep -qi 'desktop.*editors' && [ "$n" = 1 ] && echo BASE_PAYLOAD_ONLYOFFICE_ONLY_PASS || echo "BASE_PAYLOAD_ONLYOFFICE_ONLY_FAIL $(ls /usr/share/omaxian/payload/appimages 2>/dev/null | tr '\n' ' ')"; fi
	[ -x "$H/.local/bin/omaview" ] && echo OMAVIEW_BIN_PASS || echo OMAVIEW_BIN_FAIL
}
# devtwo round 20c: full ISO only (payload/openra present): bundled AppImages,
# system Flatpaks (us.zoom.Zoom may be missing: its CDN is unreachable from the
# build host, firstboot installs it online), OpenRA content + launch.
c_full() {
	local P=/usr/share/omaxian/payload a g f live=0 sel=/var/lib/omaxian/optional-flatpaks.list
	[ -d $P/openra ] || { echo FULL_SKIP_NOT_FULL_IMAGE; return; }
	grep -qw 'boot=live' /proc/cmdline && live=1
	for a in BleachBit-6.0.6-x86_64.AppImage DesktopEditors-x86_64.AppImage elecwhat-1.16.2.AppImage \
		LocalSend-1.19.0-linux-x86-64.AppImage marktext-linux-0.23.0.AppImage Obsidian-1.15.1.AppImage \
		OpenRA-Dune-2000-x86_64.AppImage OpenRA-Red-Alert-x86_64.AppImage OpenRA-Tiberian-Dawn-x86_64.AppImage \
		TaskManagerOG-1.0.0-x86_64.AppImage; do
		[ -s "$P/appimages/$a" ] && echo "FULL_PAYLOAD_APPIMAGE_PASS $a" || echo "FULL_PAYLOAD_APPIMAGE_FAIL $a"
	done
	[ "$(ls $P/appimages | wc -l)" = 10 ] && echo FULL_PAYLOAD_COUNT_PASS || echo "FULL_PAYLOAD_COUNT_FAIL $(ls $P/appimages | tr '\n' ' ')"
	for f in ch.protonmail.protonmail-bridge com.dec05eba.gpu_screen_recorder io.podman_desktop.PodmanDesktop \
		org.telegram.desktop com.discordapp.Discord io.github.nozwock.Packet it.mijorus.gearlever; do
		if flatpak list --system --app --columns=application 2>/dev/null | grep -qx "$f"; then echo "FLATPAK_PASS $f"
		elif [ $live = 0 ] && [ -f $sel ] && ! grep -qx "$f" $sel && ! grep -qx "$f" /usr/share/omaxian/flatpaks.list; then echo "FLATPAK_NOT_PICKED_PASS $f"
		else echo "FLATPAK_FAIL $f"; fi
	done
	flatpak list --system --app --columns=application 2>/dev/null | grep -qx us.zoom.Zoom && echo FLATPAK_ZOOM_PRESENT || echo FLATPAK_ZOOM_MISSING_EXPECTED
	for g in cnc d2k ra; do
		[ -n "$(find $P/openra/Content/$g -type f 2>/dev/null | head -1)" ] && echo "OPENRA_PAYLOAD_CONTENT_PASS $g" || echo "OPENRA_PAYLOAD_CONTENT_FAIL $g"
	done
	local AD=$P/appimages
	if [ $live = 0 ]; then
		# installed: user firstrun (runs at login, in background) copies AppImages + seeds ~/.config/openra
		for i in $(seq 60); do [ -e $H/.local/state/omaxian/user-firstrun.done ] && break; sleep 5; done
		[ -e $H/.local/state/omaxian/user-firstrun.done ] && echo USER_FIRSTRUN_DONE_PASS || { echo USER_FIRSTRUN_DONE_FAIL; tail -5 $H/.local/state/omaxian/user-firstrun.log 2>/dev/null; }
		for g in cnc d2k ra; do
			[ -n "$(find $H/.config/openra/Content/$g -type f 2>/dev/null | head -1)" ] && echo "OPENRA_USER_CONTENT_PASS $g" || echo "OPENRA_USER_CONTENT_FAIL $g"
		done
		ls $H/AppImages 2>/dev/null | tr '\n' ' '; echo
		for a in OpenRA-Red-Alert-x86_64.AppImage OpenRA-Tiberian-Dawn-x86_64.AppImage OpenRA-Dune-2000-x86_64.AppImage; do
			[ -s "$H/AppImages/$a" ] && echo "USER_APPIMAGE_PASS $a" || echo "USER_APPIMAGE_FAIL $a"
		done
		AD=$H/AppImages
	fi
	# launch each OpenRA mod in the user's X session; still running after 30 s = launched
	local pid env_d env_x rc
	pid=$(pgrep -u $U -n -x quickshell || pgrep -u $U -n -f 'qs ' || pgrep -u $U -n i3)
	env_d=$(tr '\0' '\n' < /proc/$pid/environ 2>/dev/null | sed -n 's/^DISPLAY=//p'); env_x=$(tr '\0' '\n' < /proc/$pid/environ 2>/dev/null | sed -n 's/^XAUTHORITY=//p')
	for a in OpenRA-Red-Alert-x86_64.AppImage OpenRA-Tiberian-Dawn-x86_64.AppImage OpenRA-Dune-2000-x86_64.AppImage; do
		timeout 30 su - $U -c "DISPLAY=${env_d:-:0} XAUTHORITY=${env_x:-$H/.Xauthority} '$AD/$a'" >/tmp/openra-$a.log 2>&1; rc=$?
		if [ $rc = 124 ] && ! grep -qiE 'fuse|cannot open|exception|error while loading' /tmp/openra-$a.log; then echo "OPENRA_LAUNCH_PASS $a"
		else echo "OPENRA_LAUNCH_FAIL $a rc=$rc $(tail -3 /tmp/openra-$a.log | tr '\n' ' ')"; fi
		pkill -u $U -f 'OpenRA' 2>/dev/null; sleep 2
	done
}
