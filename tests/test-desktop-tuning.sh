#!/bin/bash
# omaxian-session: Folio as Open/Save dialog only while it is the default file
# manager, browser video decode flags, shader cache size.
cd "$(dirname "$0")/.."; S=packages/omaxian-session; n=0; f=0
ok() { echo "ok   $*"; n=$((n+1)); }; ko() { echo "FAIL $*"; f=$((f+1)); }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
FM=$S/files/usr/bin/omaxian-default-file-manager
export OMAXIAN_INI_SET=$PWD/$S/files/usr/libexec/omaxian/ini-set OMAXIAN_FM_SYS=$W/system
fm() { local h=$1; shift; HOME=$W/$h XDG_CONFIG_HOME= XDG_STATE_HOME= sh $FM "$@" >/dev/null; }
conf() { echo "$W/$1/.config/xdg-desktop-portal/portals.conf"; }
chooser() { grep -qxF 'org.freedesktop.impl.portal.FileChooser=folio;gtk;' "$(conf "$1")" 2>/dev/null; }
mkdir -p "$W/a"
fm a strata; [ ! -e "$(conf a)" ] && ok "strata: no portals.conf" || ko "strata writes portals.conf"
fm a folio; chooser a && grep -qx 'default=gtk' "$(conf a)" && ok "folio: file chooser, gtk for the rest" || ko "folio chooser"
fm a strata; [ ! -e "$(conf a)" ] && ok "back to strata: removed" || ko "not removed"
mkdir -p "$W/b/.config/xdg-desktop-portal"; printf '[preferred]\ndefault=kde\n' > "$(conf b)"
fm b folio; chooser b && grep -qx 'default=kde' "$(conf b)" && ok "user's default backend kept" || ko "user default"
fm b strata; ! chooser b && grep -qx 'default=kde' "$(conf b)" && ok "user's file kept" || ko "user file lost"
# installed before this change: Folio default, no portals.conf
mkdir -p "$W/c/.config"; printf '[Default Applications]\ninode/directory=folio.desktop\n' > "$W/c/.config/mimeapps.list"
fm c --login; chooser c && ok "login: existing Folio users get the chooser" || ko "login sync"
rm "$(conf c)"; fm c --login; [ ! -e "$(conf c)" ] && ok "login: a removed entry stays removed" || ko "re-added"
echo folio > "$W/system"; mkdir -p "$W/d"; fm d --login; chooser d && ok "login: installer's Folio choice" || ko "system folio"
echo strata > "$W/system"; mkdir -p "$W/e"; fm e --login; [ ! -e "$(conf e)" ] && ok "login: Strata choice" || ko "system strata"
# Folio's D-Bus service gets the user's full path
svc=.local/share/dbus-1/services/org.freedesktop.impl.portal.desktop.folio.service
for h in g i; do mkdir -p "$W/$h/${svc%/*}" "$W/$h/.local/bin"; : > "$W/$h/.local/bin/folio"; chmod +x "$W/$h/.local/bin/folio"
	printf '[D-BUS Service]\nName=x\nExec=folio chooser\n' > "$W/$h/$svc"; done
fm g folio; grep -qx "Exec=$W/g/.local/bin/folio chooser" "$W/g/$svc" && ok "choosing Folio: full path in the D-Bus service" || ko "service path"
mkdir -p "$W/i/.config" "$W/i/.local/state/omaxian"; printf '[Default Applications]\ninode/directory=folio.desktop\n' > "$W/i/.config/mimeapps.list"; : > "$W/i/.local/state/omaxian/folio-chooser"
fm i --login; grep -qx "Exec=$W/i/.local/bin/folio chooser" "$W/i/$svc" && ok "login: service path fixed" || ko "login service path"
printf 'Exec=/opt/folio chooser\n' > "$W/i/$svc"; fm i --login; grep -qx 'Exec=/opt/folio chooser' "$W/i/$svc" && ok "a full path is left alone" || ko "path overwritten"
# Brave wrapper and Chromium snippet
printf '#!/bin/sh\necho "$@"\n' > "$W/brave"; chmod +x "$W/brave"
V=$S/files/etc/default/omaxian-video-decode
got=$(OMAXIAN_BRAVE=$W/brave OMAXIAN_VIDEO_CONF=$V sh $S/files/usr/bin/brave-browser-stable --incognito)
case $got in "--enable-features=AcceleratedVideoDecodeLinuxGL,"*" --incognito") ok "brave flags" ;; *) ko "brave flags: $got" ;; esac
echo 'OMAXIAN_VIDEO_FLAGS=' > "$W/off"
[ "$(OMAXIAN_BRAVE=$W/brave OMAXIAN_VIDEO_CONF=$W/off sh $S/files/usr/bin/brave-browser-stable x)" = x ] && ok "brave flags off" || ko "off"
OMAXIAN_BRAVE=$W/none sh $S/files/usr/bin/brave-browser-stable 2>/dev/null; [ $? = 127 ] && ok "no Brave: 127" || ko "no brave"
grep -q -- '--divert /usr/bin/brave-browser-stable.distrib' $S/debian/omaxian-session.preinst && ok "diversion" || ko "diversion"
got=$(env -i sh -c ". $S/files/etc/X11/Xsession.d/27omaxian-shader-cache; echo \$MESA_SHADER_CACHE_MAX_SIZE \$__GL_SHADER_DISK_CACHE_SIZE")
[ "$got" = "4G 4294967296" ] && ok "shader cache" || ko "shader cache: $got"
grep -q 'omamail ] || extra=--no-plugin' scripts/build-community-apps.sh && grep -q 'install.sh --skip-apt $extra' scripts/build-community-apps.sh \
	&& ok "omamail: no bar widget in the home template" || ko "omamail bar widget"
echo "--- $n passed, $f failed"; [ $f = 0 ]
