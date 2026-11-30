#!/bin/bash
# omaxian-firstboot: offline retry, optional packages and Flatpak picks.
# Hermetic: OMAXIAN_FB_ROOT prefix + stub curl/flatpak/dpkg-query; no network.
set -u
cd "$(dirname "$0")/.."
FB=packages/omaxian-firstboot/files/usr/sbin/omaxian-firstboot
pass=0; fail=0
ok() { echo "ok   $*"; pass=$((pass+1)); }; bad() { echo "FAIL $*"; fail=$((fail+1)); }

setup() { # setup <online 0|1>
	T=$(mktemp -d)
	mkdir -p $T/var/log $T/var/lib/omaxian $T/usr/share/omaxian/payload/appimages $T/bin $T/etc/apt
	printf 'deb http://deb.example/merged excalibur main\n' > $T/etc/apt/sources.list
	printf '# comment\napp.One\nio.podman_desktop.PodmanDesktop\nus.zoom.Zoom\n' > $T/usr/share/omaxian/flatpaks.list
	printf 'alpha\t*alpha*\tgithub\tx/alpha|re\nbeta\t*beta*\tpayload\t-\nextra\t-\turl\thttps://x.example/Extra.AppImage\toptional\t-\tExtra: an extra app\n' > $T/usr/share/omaxian/appimages.manifest
	touch $T/usr/share/omaxian/payload/appimages/Alpha-1.AppImage $T/usr/share/omaxian/payload/appimages/beta.appimage
	printf 'app.One\nio.podman_desktop.PodmanDesktop\nus.zoom.Zoom\norg.telegram.desktop\n' > $T/flatpaks-installed
	printf '# generated\nchat-telegram|org.telegram.desktop\n' > $T/usr/share/omaxian/optional-flatpaks.list
	: > $T/var/lib/omaxian/optional-pending.list
	printf 'krita\npodman\n' > $T/var/lib/omaxian/optional-packages.list
	cat > $T/bin/curl <<S
#!/bin/sh
[ "$1" = 1 ] && { echo 200; exit 0; }
case "\$*" in *http_code*) echo 000;; esac; exit 7
S
	cat > $T/bin/flatpak <<S
#!/bin/sh
echo "\$*" >> $T/flatpak.log
[ "\$1" = info ] && { grep -qx "\$3" $T/flatpaks-installed; exit; }
if [ "\$1" = uninstall ]; then for a; do p=\$a; done; sed -i "/^\$p\\\$/d" $T/flatpaks-installed; fi
if [ "\$1" = install ]; then for a; do p=\$a; done; echo "\$p" >> $T/flatpaks-installed; fi
exit 0
S
	printf '#!/bin/sh\necho installed\n' > $T/bin/dpkg-query
	chmod +x $T/bin/*
}
run() { PATH=$T/bin:/usr/bin:/bin OMAXIAN_FB_ROOT=$T timeout 30 bash $FB "$@"; echo $?; }
done_() { [ -f $T/var/lib/omaxian/firstboot.done ]; }
log() { cat $T/var/log/omaxian-firstboot.log; }

# 1 offline: nothing is marked done, nothing is removed, retried at next boot
setup 0; : > $T/var/lib/omaxian/optional-flatpaks.list; rc=$(run --now)
! done_ && [ "$rc" = 0 ] && log | grep -q "offline: will retry" && grep -qx org.telegram.desktop $T/flatpaks-installed && ! grep -q "^uninstall" $T/flatpak.log 2>/dev/null \
	&& ok "offline: not done, retries, nothing uninstalled" || { bad "offline"; log; }; rm -rf $T
# 2 online, pending optional package, but apt-get update fails (e.g.
#    apt.omaxian.org or another source unreachable): firstboot goes on with the
#    lists it has, installs the package and clears it from the pending list
setup 1; echo krita > $T/var/lib/omaxian/optional-pending.list
cat > $T/bin/dpkg-query <<S
#!/bin/sh
for a; do p=\$a; done; grep -qx "\$p" $T/dpkg-installed 2>/dev/null && echo installed || echo not-installed
S
cat > $T/bin/apt-get <<S
#!/bin/sh
case " \$* " in *" update "*) echo "E: Failed to fetch https://apt.omaxian.org/dists/excalibur/InRelease"; exit 100;; esac
for a; do p=\$a; done; echo "\$p" >> $T/dpkg-installed; exit 0
S
chmod +x $T/bin/*; rc=$(run --now)
[ "$rc" = 0 ] && log | grep -q "apt-get update reported errors (continuing" && log | grep -q "apt: optional packages installed" && [ ! -s $T/var/lib/omaxian/optional-pending.list ] \
	&& ok "apt-get update failing: firstboot continues, krita installed" || { bad "apt update failure"; log; }; rm -rf $T
# Telegram = optional Flatpak group (config/optional-groups.list field 6)
FPS=var/lib/omaxian/optional-flatpaks.list
FPS=var/lib/omaxian/optional-flatpaks.list
inst() { grep -q "^install --system -y --noninteractive flathub $1\$" $T/flatpak.log; }
# 3 Telegram (optional Flatpak group) picked: installed from Flathub
setup 1; echo org.telegram.desktop > $T/$FPS; sed -i '/telegram/d' $T/flatpaks-installed; run --now >/dev/null
inst org.telegram.desktop && ok "Telegram picked: installed from Flathub" || { bad "telegram install"; cat $T/flatpak.log; log; }; rm -rf $T
# 4 not picked: not installed
setup 1; : > $T/$FPS; sed -i '/telegram/d' $T/flatpaks-installed; run --now >/dev/null
! inst org.telegram.desktop && ok "Telegram not picked: not installed" || { bad "telegram skip"; cat $T/flatpak.log; }; rm -rf $T
# 5 no record (not installed by Calamares): group default (picked)
setup 1; sed -i '/telegram/d' $T/flatpaks-installed; run --now >/dev/null
inst org.telegram.desktop && ok "no pick record: Telegram installed (group default)" || { bad "no record"; log; }; rm -rf $T
# 6 Podman Desktop only when Containers was picked
setup 1; sed -i '/podman/d' $T/flatpaks-installed $T/var/lib/omaxian/optional-packages.list; run --now >/dev/null
! inst io.podman_desktop.PodmanDesktop && ok "Podman Desktop skipped (containers not picked)" || { bad "podman skip"; log; }; rm -rf $T
setup 1; sed -i '/podman/d' $T/flatpaks-installed; run --now >/dev/null
inst io.podman_desktop.PodmanDesktop && ok "Podman Desktop installed (containers picked)" || { bad "podman"; log; }; rm -rf $T
echo "$pass passed, $fail failed"; [ $fail = 0 ]
