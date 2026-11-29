#!/bin/bash
# Omaxian OS 0.4.0 "Tato Shippuden": offline checks for the release delta.
# Hermetic aside from a tiny local reprepro (no ISO, no signing key, no network
# except nothing: the apt fixture is file://).
set -u
cd "$(dirname "$0")/.."
pass=0; fail=0
ok() { echo "ok   $*"; pass=$((pass+1)); }
bad() { echo "FAIL $*"; fail=$((fail+1)); }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT

# versions and codename already covered in test-space-cat.sh; re-state the pin.
( . config/build.conf
  [ "$OMAXIAN_VERSION" = 0.4.0 ] && [ "$OMAXIAN_CODENAME" = "Tato Shippuden" ] \
    && [ "$OMAXIAN_CODENAME_ID" = tato-shippuden ] && [ "$OMAXIAN_SHELL_REF" = v1.3.1 ] ) \
  && ok "0.4.0 Tato Shippuden, shell v1.3.1" || bad "version/shell"

# wifi file is exact
printf '%s\n' '[connection]' 'wifi.powersave = 2' > "$T/wifi.want"
cmp -s "$T/wifi.want" packages/omaxian-base/files/etc/NetworkManager/conf.d/wifi-powersave-off.conf \
  && ok "wifi.powersave = 2 exactly" || bad "wifi conf"

# elogind drop-in
E=packages/omaxian-base/files/etc/elogind/logind.conf.d/omaxian.conf
grep -qx '\[Login\]' "$E" && grep -qx 'IdleAction=ignore' "$E" \
  && grep -qx 'HandleLidSwitchExternalPower=ignore' "$E" \
  && ok "elogind drop-in IdleAction and lid switch" || bad "elogind"

# removed and added packages
! grep -qx ymuse config/package-lists/*.list && ! grep -qx viewnior config/package-lists/*.list \
  && ! grep -q viewnior packages/omaxian-session/debian/control \
  && ! grep -q 'com.github.neithern.g4music' config/flatpaks.list \
  && grep -qx heif-thumbnailer config/package-lists/40-user.list \
  && grep -qx qt6-image-formats-plugins config/package-lists/40-user.list \
  && grep -q 'ymuse viewnior' config/apt/preferences.d/20-omaxian-blocklist.pref \
  && ok "ymuse, viewnior, g4music removed; heif and qt6 image plugins kept" || bad "package delta"

# kernel and mesa stay on excalibur-backports, unpinned 7.x
grep -q 'linux-image-7\.\*' config/apt/preferences.d/10-omaxian-backports.pref \
  && grep -q 'mesa-\*' config/apt/preferences.d/10-omaxian-backports.pref \
  && grep -q 'need 7.x from backports' scripts/build-rootfs.sh \
  && grep -q 'need the excalibur-backports build' scripts/build-rootfs.sh \
  && ok "kernel 7.x and Mesa come from excalibur-backports" || bad "backports pins"

grep -q 'Latest stable' config/build.conf && ( . config/build.conf; [ "$STRATA_VERSION" = 1.2.2 ] ) \
  && ok "Strata 1.2.2 is still the latest stable release" || bad "strata"

# live session does not enable community plugins
! grep -q 'seeding community plugins' scripts/gen-home-template.sh \
  && grep -q 'default plugins only' scripts/gen-home-template.sh \
  && ok "home template does not enable community plugins" || bad "live plugins"

# branding links
grep -q 'supportUrl:.*"https://github.com/aozora/omaxian-os"' packages/omaxian-branding/files-static/calamares/branding.desc \
  && grep -q 'knownIssuesUrl:.*"https://github.com/aozora/omaxian-os/issues"' packages/omaxian-branding/files-static/calamares/branding.desc \
  && ok "Calamares support and known-issues links" || bad "branding urls"

# plugins page is in the installer sequence
grep -q 'netinstall@plugins' packages/omaxian-calamares-settings/files/etc/calamares/settings.conf \
  && grep -q 'omaxianplugins' packages/omaxian-calamares-settings/files/etc/calamares/settings.conf \
  && ok "Calamares community plugins page and install job" || bad "plugins page"

# plugin page generator
mkdir -p "$T/plugins/demo"
python3 - <<PY
import json
json.dump({"id":"demo.plugin","name":"Demo Plugin","description":"A demo","version":"1"}, open("$T/plugins/demo/manifest.json","w"))
PY
python3 scripts/gen-plugin-netinstall.py "$T/plugins" "$T/plugins.conf"
python3 - "$T/plugins.conf" <<'PY' && ok "plugin page shows the short name and hides the marker" || bad "plugin page"
import sys, yaml
d=yaml.safe_load(open(sys.argv[1]))
g=d["groups"][0]
assert g["name"]=="Community plugins" and g["selected"] is False
s=g["subgroups"][0]
assert s["name"]=="Demo Plugin" and s["selected"] is False and s.get("hidden") is False
h=s["subgroups"][0]
assert h["hidden"] is True and h["packages"]==["omaxian-pick:plugin:demo.plugin"]
PY

# enable script
SRC=$T/srcplug/demo.plugin
mkdir -p "$SRC" "$T/home/.local/share/omarchy" "$T/usr/share/omaxian/home-template/.local/share/omarchy"
printf '%s\n' '{"id":"demo.plugin","name":"Demo","version":"1","kinds":["service"]}' > "$SRC/manifest.json"
echo 'plugin' > "$SRC/marker.txt"
printf '%s\n' '{"bar":{"layout":{"right":[]}},"plugins":[]}' > "$T/home/.local/share/omarchy/shell.json"
cp "$T/home/.local/share/omarchy/shell.json" "$T/usr/share/omaxian/home-template/.local/share/omarchy/shell.json"
python3 packages/omaxian-session/files/usr/libexec/omaxian/enable-community-plugins \
  --source "$T/srcplug" --home "$T/home" --root "$T" --also-template demo.plugin >/dev/null
python3 - "$T/home" "$T/usr/share/omaxian/home-template" <<'PY' && ok "enable-community-plugins copies and enables the pick" || bad "enable plugins"
import json, os, sys
home, tpl = sys.argv[1:]
for root in (home, os.path.join(tpl)):
    assert os.path.isfile(os.path.join(root, ".config/omarchy/plugins/demo.plugin/marker.txt"))
    shell=json.load(open(os.path.join(root, ".config/omarchy/shell.json")))
    assert {"id":"demo.plugin"} in shell["plugins"]
PY
# both calibrators: pulse is dropped
mkdir -p "$T/srcplug/omaxian-speaker-pulseaudio-calibrator" "$T/srcplug/omaxian-speaker-pipewire-calibrator"
for id in omaxian-speaker-pulseaudio-calibrator omaxian-speaker-pipewire-calibrator; do
  printf '%s\n' "{\"id\":\"$id\",\"name\":\"$id\",\"version\":\"1\",\"kinds\":[\"service\"]}" > "$T/srcplug/$id/manifest.json"
done
python3 packages/omaxian-session/files/usr/libexec/omaxian/enable-community-plugins \
  --source "$T/srcplug" --home "$T/home" \
  omaxian-speaker-pulseaudio-calibrator omaxian-speaker-pipewire-calibrator >/dev/null
[ -d "$T/home/.config/omarchy/plugins/omaxian-speaker-pipewire-calibrator" ] \
  && [ ! -d "$T/home/.config/omarchy/plugins/omaxian-speaker-pulseaudio-calibrator" ] \
  && ok "PipeWire calibrator wins when both are picked" || bad "calibrator exclusivity"

# TUI uses theme colors, filters, and is launchable without a tty via --self-check
printf '%s\n' 'background = "#112233"' 'foreground = "#eeeecc"' 'accent = "#44aa77"' > "$T/colors.toml"
mkdir -p "$T/share"
printf '%s\n' 'chat-telegram|Telegram|Telegram Desktop|true||org.telegram.desktop|Internet applications' > "$T/share/optional-groups.list"
printf '%s\n' $'cursor\t-\tjson\thttps://example\toptional\t-\tCursor: editor' > "$T/share/appimages.manifest"
OMAXIAN_THEME_COLORS=$T/colors.toml OMAXIAN_SHARE=$T/share \
  python3 packages/omaxian-firstboot/files/usr/bin/omaxian-optional-tui --self-check >"$T/tui.out"
grep -q 'THEME background=#112233 foreground=#eeeecc accent=#44aa77 source=file' "$T/tui.out" \
  && grep -q 'FILTER cursor -> cursor' "$T/tui.out" \
  && ok "TUI self-check: theme colors and filter" || { bad "tui"; cat "$T/tui.out"; }

# shell pin checks against a fixture
FIX=$T/shell
mkdir -p "$FIX/community-apps/omarchy-local-ai" "$FIX/community-plugins/mirecad.omakeepick"
echo v1.3.1 > "$FIX/version"
echo 'url=https://example.invalid/local-ai.tar.gz' > "$FIX/community-apps/omarchy-local-ai/.omaxian-prebuilt"
echo 'release 0.16.1' > "$FIX/community-apps/omarchy-local-ai/README.md"
printf '%s\n' '{"id":"mirecad.omakeepick","name":"OmaKeePick","version":"0.1.10"}' > "$FIX/community-plugins/mirecad.omakeepick/manifest.json"
bash scripts/check-shell-pins.sh "$FIX" "$T/versions.txt" >/dev/null \
  && grep -qx 'omakeepick 0.1.10' "$T/versions.txt" \
  && grep -qx 'omarchy-local-ai 0.16.1' "$T/versions.txt" \
  && ok "shell pin check requires v1.3.1, OmaKeePick 0.1.10, local-ai 0.16.1" || bad "shell pins"
echo v1.3.0 > "$FIX/version"
bash scripts/check-shell-pins.sh "$FIX" "$T/nope" >/dev/null 2>&1 && bad "shell pin accepted v1.3.0" || ok "shell pin rejects anything but v1.3.1"

# prebuild keeps a supplied binary and replaces the compiler installer
PK=$T/stage/mirecad.omakeepick
mkdir -p "$PK/bin" "$PK/daemon"
printf '%s\n' '{"id":"mirecad.omakeepick","name":"OmaKeePick","version":"0.1.10"}' > "$PK/manifest.json"
cat > "$PK/bin/omakeepickd" <<'EOF'
#!/bin/sh
echo "omakeepickd 0.1.10"
EOF
chmod 755 "$PK/bin/omakeepickd"
echo 'echo compiling >&2; exit 97' > "$PK/bin/install"
bash scripts/prebuild-omakeepick.sh "$T/stage" >/dev/null
grep -q 'pre-built omakeepickd' "$PK/bin/install" \
  && bash "$PK/bin/install" | grep -q '0.1.10' \
  && ok "OmaKeePick installer no longer compiles" || bad "omakeepick prebuild"

# apt: reprepro cannot say Architectures: all; we publish binary-all afterwards
if ! command -v reprepro >/dev/null; then
  bad "reprepro missing"
else
  R=$T/repo
  mkdir -p "$T/deb-all/DEBIAN" "$T/deb-amd/DEBIAN" "$R/conf"
  printf '%s\n' 'Package: omaxian-sample' 'Version: 1' 'Section: misc' 'Priority: optional' 'Architecture: all' 'Maintainer: t <t@e>' 'Description: sample' > "$T/deb-all/DEBIAN/control"
  printf '%s\n' 'Package: omaxian-sample-bin' 'Version: 1' 'Section: misc' 'Priority: optional' 'Architecture: amd64' 'Maintainer: t <t@e>' 'Description: sample' > "$T/deb-amd/DEBIAN/control"
  dpkg-deb -b "$T/deb-all" "$T/all.deb" >/dev/null
  dpkg-deb -b "$T/deb-amd" "$T/amd.deb" >/dev/null
  cat > "$R/conf/distributions" <<EOF
Origin: apt.omaxian.org
Label: Omaxian OS
Suite: excalibur
Codename: excalibur
Architectures: amd64
Components: main
Description: test
EOF
  echo 'verbose' > "$R/conf/options"
  # reprepro itself refuses the architecture name "all"
  sed 's/Architectures: amd64/Architectures: amd64 all/' "$R/conf/distributions" > "$R/conf/bad"
  mv "$R/conf/distributions" "$R/conf/distributions.ok"
  mv "$R/conf/bad" "$R/conf/distributions"
  if reprepro -b "$R" export excalibur >/dev/null 2>"$T/rep.err"; then
    bad "reprepro accepted architecture all"
  else
    grep -q "architecture called 'all'" "$T/rep.err" && ok "reprepro rejects Architectures: all" || { bad "unexpected reprepro error"; cat "$T/rep.err"; }
  fi
  mv "$R/conf/distributions.ok" "$R/conf/distributions"
  reprepro -b "$R" includedeb excalibur "$T/all.deb" "$T/amd.deb" >/dev/null
  python3 scripts/publish-binary-all.py "$R" excalibur >/dev/null
  grep -q '^Architectures: amd64 all$' "$R/dists/excalibur/Release" \
    && grep -q '^Package: omaxian-sample$' "$R/dists/excalibur/main/binary-all/Packages" \
    && grep -q '^Package: omaxian-sample$' "$R/dists/excalibur/main/binary-amd64/Packages" \
    && ! grep -q '^Package: omaxian-sample-bin$' "$R/dists/excalibur/main/binary-all/Packages" \
    && ok "binary-all published; all-packages stay in amd64 too" || bad "binary-all index"
  # apt client that asks for amd64 and all must not print the notice
  mkdir -p "$T/apt/etc/apt/sources.list.d" "$T/apt/var/lib/apt/lists/partial" "$T/apt/var/cache/apt/archives/partial" "$T/apt/var/lib/dpkg"
  : > "$T/apt/var/lib/dpkg/status"
  cat > "$T/apt/etc/apt/sources.list.d/omaxian.sources" <<EOF
Types: deb
URIs: file://$R
Suites: excalibur
Components: main
Architectures: amd64 all
Trusted: yes
EOF
  apt-get -o Dir="$T/apt" -o Dir::State::status="$T/apt/var/lib/dpkg/status" update >"$T/apt.out" 2>&1 || true
  if grep -q "doesn't support architecture 'all'" "$T/apt.out" || grep -q 'binary-all' "$T/apt.out" && grep -q Skipping "$T/apt.out"; then
    bad "apt still skips binary-all"; cat "$T/apt.out"
  else
    ok "apt update does not skip binary-all"
  fi
fi

# signing script: local keyring, refuses the throwaway key, no embedded secret
grep -q 'DO NOT TRUST' scripts/sign-repo.sh \
  && ! grep -q 'BEGIN PGP PRIVATE' scripts/sign-repo.sh \
  && grep -q '5CD4C2DB72E18C42DB59FD87F899ACD0AF4C4E75' scripts/sign-repo.sh \
  && ok "sign-repo.sh uses the published subkey and embeds no secret" || bad "sign-repo source"
# a throwaway key is refused
export GNUPGHOME=$T/gnupg
mkdir -p "$GNUPGHOME"; chmod 700 "$GNUPGHOME"
gpg --batch --quiet --pinentry-mode loopback --passphrase '' \
  --quick-gen-key "Omaxian OS TEST archive key (DO NOT TRUST) <test@omaxian.invalid>" ed25519 sign 1y >/dev/null
FPR=$(gpg --batch --with-colons --list-secret-keys | awk -F: '/^fpr/{print $10; exit}')
if OMAXIAN_SIGN_KEY=$FPR OMAXIAN_KEY_DIR=$T/keys LOCALREPO=$R bash scripts/sign-repo.sh >/dev/null 2>"$T/sign.err"; then
  bad "sign-repo accepted the test key"
else
  grep -q 'throwaway' "$T/sign.err" && ok "sign-repo refuses the throwaway key" || { bad "sign-repo refusal"; cat "$T/sign.err"; }
fi
# a normal test-only key (uid does not say DO NOT TRUST) can sign the fixture.
# It is not the publishable image keyring; OMAXIAN_KEY_DIR keeps it out of keys/.
rm -rf "$GNUPGHOME"; mkdir -p "$GNUPGHOME"; chmod 700 "$GNUPGHOME"
gpg --batch --quiet --pinentry-mode loopback --passphrase '' \
  --quick-gen-key "Fixture Signer <fixture@example.invalid>" ed25519 sign 1y >/dev/null
FPR=$(gpg --batch --with-colons --list-secret-keys | awk -F: '/^fpr/{print $10; exit}')
if OMAXIAN_SIGN_KEY=$FPR OMAXIAN_KEY_DIR=$T/keys LOCALREPO=$R bash scripts/sign-repo.sh >"$T/sign.out" 2>&1; then
  gpgv --keyring "$R/omaxian-archive-keyring.pgp" "$R/dists/excalibur/InRelease" >/dev/null 2>&1 \
    && gpgv --keyring "$R/omaxian-archive-keyring.pgp" "$R/dists/excalibur/Release.gpg" "$R/dists/excalibur/Release" >/dev/null 2>&1 \
    && ok "sign-repo signs Release from the local keyring" || bad "gpgv"
else
  bad "sign-repo failed on a local fixture key"; cat "$T/sign.out"
fi
# image keyring gate
printf 'DO NOT TRUST' > "$T/badkey"
bash scripts/check-image-keyring.sh "$T/badkey" >/dev/null 2>&1 && bad "image keyring accepted DO NOT TRUST" || ok "image keyring refuses a test key"
OMAXIAN_ALLOW_TEST_KEY=1 bash scripts/check-image-keyring.sh "$T/badkey" >/dev/null 2>&1 \
  && ok "ALLOW_TEST_KEY is explicit" || bad "ALLOW_TEST_KEY"

# signing docs no longer tell you to paste the secret into the environment as the way to sign
grep -q 'sign-repo.sh' scripts/resign-repo.sh && ok "resign-repo.sh delegates to sign-repo.sh" || bad "resign wrapper"

echo "== $pass passed, $fail failed"
[ "$fail" = 0 ]
