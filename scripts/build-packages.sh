#!/bin/bash
# Build the Omaxian OS .debs into $OUTDIR/debs.
#   build-packages.sh [pkg ...]   (default: all)
# Packages are staged in $BUILDDIR/pkg/<name> so generated/vendored content
# never lands in the git tree.
. "$(dirname "$0")/lib.sh"
need dpkg-buildpackage dh rsvg-convert grub-mkfont python3 curl jq
ALL="omaxian-base omaxian-branding omaxian-fonts-nerd omaxian-session omaxian-strata omaxian-firstboot omaxian-calamares-settings omaxian-voxtype omaxian-ydotool omaxian-typecase rustic"
PKGS=${*:-$ALL}
STAGE="$BUILDDIR/pkg"; DEBS="$OUTDIR/debs"; mkdir -p "$STAGE" "$DEBS"
OMX="$BUILDDIR/src/omaxian"
cp_tree() { mkdir -p "$2"; cp -a "$1/." "$2/"; }

prep_omaxian-base() {
	local d=$1 f=$1/files
	mkdir -p "$f/etc/apt/preferences.d" "$f/etc/apt/apt.conf.d" "$f/usr/share/keyrings"
	cp "$TOPDIR"/config/apt/preferences.d/*.pref "$f/etc/apt/preferences.d/"
	cp "$TOPDIR"/config/apt/apt.conf.d/* "$f/etc/apt/apt.conf.d/"
	kr="$TOPDIR/keys/public/omaxian-archive-keyring.pgp"
	if ! "$TOPDIR/scripts/check-image-keyring.sh" "$kr"; then
		if [ "${OMAXIAN_ALLOW_TEST_KEY:-}" = 1 ]; then
			"$TOPDIR/scripts/gen-test-key.sh"
		else
			die "no publishable archive keyring at $kr. On the machine that holds the signing subkey run: scripts/sign-repo.sh --export-public"
		fi
	fi
	cp "$kr" "$f/usr/share/keyrings/"
	cat > "$f/etc/omaxian-release" <<EOR
NAME="Omaxian OS"
VERSION="$OMAXIAN_VERSION ($OMAXIAN_CODENAME)"
VERSION_ID="$OMAXIAN_VERSION"
VERSION_CODENAME=$OMAXIAN_CODENAME_ID
CODENAME="$OMAXIAN_CODENAME"
BASE="Devuan $DEVUAN_SUITE"
OMAXIAN_SHELL="$OMAXIAN_SHELL_REF"
HOME_URL="https://omaxian.org"
EOR
	# os-release branding; base-files' copy is diverted by omaxian-base.preinst
	local vid=${OMAXIAN_VERSION//\~/-}
	mkdir -p "$f/usr/lib"
	cat > "$f/usr/lib/os-release" <<EOR
PRETTY_NAME="Omaxian OS $OMAXIAN_VERSION ($OMAXIAN_CODENAME)"
NAME="Omaxian OS"
VERSION_ID="$vid"
VERSION="$OMAXIAN_VERSION ($OMAXIAN_CODENAME)"
VERSION_CODENAME=$OMAXIAN_CODENAME_ID
# apt uses its sources.list, not os-release; tools that need the base
# release read these (cf. UBUNTU_CODENAME on Ubuntu derivatives).
DEVUAN_CODENAME="$DEVUAN_SUITE"
DEBIAN_CODENAME="trixie"
ID=omaxian
ID_LIKE="devuan debian"
HOME_URL="https://omaxian.org/"
SUPPORT_URL="https://omaxian.org/support"
BUG_REPORT_URL="https://github.com/aozora/omaxian/issues"
LOGO=omaxian
EOR
}
prep_omaxian-branding() {
	[ -d "$OMX" ] || "$TOPDIR/scripts/fetch-omaxian.sh"
	bash "$1/tools/gen-assets.sh" "$OMX" "$1/assets"
	sed -i -e "s/@VERSION@/$OMAXIAN_VERSION/g" -e "s/@CODENAME@/$OMAXIAN_CODENAME/g" \
		"$1"/assets/usr/share/calamares/branding/omaxian/branding.desc \
		"$1"/assets/usr/share/plymouth/themes/omaxian/omaxian.script \
		"$1"/assets/usr/share/grub/themes/omaxian/theme.txt
}
prep_omaxian-session() {
	local d=$1
	"$TOPDIR/scripts/fetch-omaxian.sh" # no-op when OMAXIAN_SHELL_REF is already vendored
	mkdir -p "$d/vendor/src"
	# runtime pieces of the Omaxian repo (omarchy-quattro is only needed to
	# render the home template; its themes are already inside it)
	for x in scripts omaxian packaging version LICENSE README.md omaxian-plugins.sh; do cp -a "$OMX/$x" "$d/vendor/src/"; done
	# omaxian-plugins.sh looks for the plugin ports next to itself: point it at
	# the filtered, pre-built set shipped as /usr/share/omaxian/community-plugins
	ln -sfn ../community-plugins "$d/vendor/src/community-plugins"
	# deprecated sysstats widget (see gen-home-template.sh)
	rm -f "$d/vendor/src/omaxian/.local/share/omarchy/shell/plugins/bar/widgets/SysStats".{qml,manifest.json} \
		"$d/vendor/src/omaxian/.local/share/omarchy/shell/scripts/gpu.sh"
	bash "$TOPDIR/scripts/patch-shell.sh" "$d/vendor/src/omaxian"
	bash "$TOPDIR/scripts/gen-home-template.sh" "$OMX" "$d/vendor/home-template"
	rm -rf "$d/vendor/community-plugins"
	mkdir -p "$d/vendor/community-plugins"
	printf '%s\n' "Community plugin trees shipped for the installer. The live session does not enable them." \
		> "$d/vendor/community-plugins/README"
	if [ -d "$OMX/community-plugins" ]; then
		local plug
		for plug in "$OMX"/community-plugins/*; do
			[ -f "$plug/manifest.json" ] || continue
			cp -a "$plug" "$d/vendor/community-plugins/"
		done
		"$TOPDIR/scripts/prebuild-omakeepick.sh" "$d/vendor/community-plugins"
	fi
	"$TOPDIR/scripts/check-shell-pins.sh" "$OMX" "$d/vendor/prebuilt-versions"
	"$TOPDIR/scripts/check-community-deps.sh" "$OMX"
	cp "$OMX/packaging/sysvinit/power-profiles-daemon" "$d/debian/omaxian-session.power-profiles-daemon.init"
	# upstream version = the pinned tag (OMAXIAN_SHELL_REF). Normalize a short
	# vX.Y tag to X.Y.0 so the Debian version sorts above older X.Y.Z releases
	# (e.g. v1.1 → 1.1.0-1 > 1.0.6-2). The repo's "version" file can lag.
	local up rev fv; up=${OMAXIAN_SHELL_REF#v}; fv=$(tr -d 'v\n' < "$OMX/version" 2>/dev/null)
	case "$up" in
		[0-9]*.[0-9]*.[0-9]*) ;;
		[0-9]*.[0-9]*) up="${up}.0" ;;
	esac
	[ "$fv" = "${OMAXIAN_SHELL_REF#v}" ] || [ "$fv" = "$up" ] 		|| msg "WARNING: omaxian $OMAXIAN_SHELL_REF: its version file says ${fv:-nothing}; packaging as $up"
	rev=$(sed -n '1s/.*(\([^)]*\)).*/\1/p' "$d/debian/changelog"); rev=${rev##*-}
	sed -i "1s/([^)]*)/($up-${rev:-1})/" "$d/debian/changelog" || true
}
prep_omaxian-fonts-nerd() {
	"$TOPDIR/scripts/fetch-nerd-fonts.sh" "$1/upstream"
	local v; v=$(sed -n '1s/.*(\([^-)]*\).*/\1/p' "$1/debian/changelog")
	[ "$v" = "$NERD_FONTS_VERSION" ] || die "omaxian-fonts-nerd changelog ($v) != NERD_FONTS_VERSION ($NERD_FONTS_VERSION)"
}
prep_omaxian-strata() {
	local v; v=$(sed -n '1s/.*(\([^-)]*\).*/\1/p' "$1/debian/changelog")
	[ "$v" = "$STRATA_VERSION" ] || die "omaxian-strata changelog ($v) != STRATA_VERSION ($STRATA_VERSION)"
	"$TOPDIR/scripts/fetch-strata.sh" "$1/upstream"
}
prep_omaxian-firstboot() {
	mkdir -p "$1/files/usr/share/omaxian"
	cp "$TOPDIR/config/flatpaks.list" "$TOPDIR/config/appimages.manifest" "$TOPDIR/config/optional-groups.list" \
		"$TOPDIR/config/optional-groups-extra.list" "$1/files/usr/share/omaxian/"
	# omaxian-optional: VoxType for systems from an older ISO = this pinned
	# upstream .deb (the build verifies its signature, scripts/fetch-voxtype.sh)
	# + the omaxian-voxtype .deb
	printf 'VOXTYPE_URL=https://github.com/%s/releases/download/v%s/voxtype_%s-%s_amd64.deb\nVOXTYPE_SHA256=%s\n' \
		"$VOXTYPE_REPO" "$VOXTYPE_VERSION" "$VOXTYPE_VERSION" "$VOXTYPE_DEB_REV" "$VOXTYPE_DEB_SHA256" \
		> "$1/files/usr/share/omaxian/voxtype.pin"
	bash "$TOPDIR/scripts/gen-netinstall.sh" --optional-flatpaks "$TOPDIR/config/optional-groups.list" \
		"$1/files/usr/share/omaxian/optional-flatpaks.list"
}
prep_omaxian-calamares-settings() {
	bash "$TOPDIR/scripts/gen-netinstall.sh" "$TOPDIR/config/optional-groups.list" "$1/files/etc/calamares/modules/netinstall.conf" \
		--appimages "$TOPDIR/config/appimages.manifest"
	local plugins="$BUILDDIR/src/omaxian/community-plugins"
	[ -d "$plugins" ] || plugins="$1/files/usr/share/omaxian/empty-plugins"
	mkdir -p "$1/files/usr/share/omaxian/empty-plugins"
	python3 "$TOPDIR/scripts/gen-plugin-netinstall.py" "$plugins" \
		"$1/files/etc/calamares/modules/netinstall-plugins.conf"
}
prep_omaxian-voxtype() { # integration only; the upstream .deb is fetched by build-rootfs
	local v; v=$(sed -n '1s/.*(\([^-)]*\).*/\1/p' "$1/debian/changelog")
	[ "$v" = "$VOXTYPE_VERSION" ] || die "omaxian-voxtype changelog ($v) != VOXTYPE_VERSION ($VOXTYPE_VERSION)"
}

prep_omaxian-typecase() {
	bash "$TOPDIR/scripts/fetch-third-party.sh" "" "$1/upstream"
	local c; c=$(cat "$1/upstream/.commit")
	[ "$c" = "$TYPECASE_COMMIT" ] || die "typecase commit $c != $TYPECASE_COMMIT"
}
prep_rustic() {
	bash "$TOPDIR/scripts/fetch-third-party.sh" "$1/upstream" ""
	local v; v=$(sed -n '1s/.*(\([^-)]*\).*/\1/p' "$1/debian/changelog")
	[ "$v" = "$RUSTIC_VERSION" ] || die "rustic changelog ($v) != RUSTIC_VERSION ($RUSTIC_VERSION)"
}
prep_omaxian-ydotool() { # pinned upstream source (sha256) into upstream/
	local v; v=$(sed -n '1s/.*(\([^-)]*\).*/\1/p' "$1/debian/changelog")
	[ "$v" = "$YDOTOOL_VERSION" ] || die "omaxian-ydotool changelog ($v) != YDOTOOL_VERSION ($YDOTOOL_VERSION)"
	bash "$TOPDIR/scripts/fetch-ydotool.sh" "$1/upstream"
}

for p in $PKGS; do
	msg "== $p"
	rm -rf "${STAGE:?}/$p"; mkdir -p "$STAGE/$p"
	cp_tree "$TOPDIR/packages/$p" "$STAGE/$p/$p"
	"prep_$p" "$STAGE/$p/$p"
	( cd "$STAGE/$p/$p" && dpkg-buildpackage -b -us -uc -d > "$STAGE/$p/build.log" 2>&1 ) \
		|| { tail -40 "$STAGE/$p/build.log"; die "$p failed (log: $STAGE/$p/build.log)"; }
	for deb in "$STAGE/$p"/*.deb; do rm -f "$DEBS/$(basename "$deb" | cut -d_ -f1)"_*.deb; done
	cp "$STAGE/$p"/*.deb "$DEBS/"
	ls -1 "$STAGE/$p"/*.deb | sed 's/^/   /'
done
# No staged binary may need a glibc newer than the image's (Devuan excalibur 2.41).
bash "$TOPDIR/scripts/check-glibc.sh" "$DEBS"/*.deb
msg "debs in $DEBS"
