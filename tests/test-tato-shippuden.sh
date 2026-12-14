#!/bin/bash
# Omaxian OS 0.4.x "Tato Shippuden": offline checks for the release delta.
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
  [ "$OMAXIAN_VERSION" = 0.4.3 ] && [ "$OMAXIAN_CODENAME" = "Tato Shippuden" ] \
    && [ "$OMAXIAN_CODENAME_ID" = tato-shippuden ] && [ "$OMAXIAN_SHELL_REF" = v1.3.5 ] ) \
  && ok "0.4.3 Tato Shippuden, shell v1.3.5" || bad "version/shell"

# artwork: the two files at the root of the shell repo, nothing from omaxian-logos
G=packages/omaxian-branding/tools/gen-assets.sh
grep -qF 'LOGO="$SRC/logo.svg"; WORDMARK="$SRC/wordmark.svg"' "$G" && ! grep -q 'omaxian-logos' "$G" \
  && ok "branding uses logo.svg and wordmark.svg" || bad "branding artwork sources"

# separate unencrypted /boot: one disk password prompt, on the Plymouth screen
python3 - <<'PY' && ok "partition layout: unencrypted /boot, LUKS2, root takes the picked filesystem" || bad "partition layout"
import sys, yaml
c = yaml.safe_load(open("packages/omaxian-calamares-settings/files/etc/calamares/modules/partition.conf"))
boot, root = c["partitionLayout"]
sys.exit(not (boot["mountPoint"] == "/boot" and boot["noEncrypt"] is True and boot["filesystem"] == "ext4"
    and root["mountPoint"] == "/" and root["filesystem"] == "unknown" and not root.get("noEncrypt")
    and c["showNotEncryptedBootMessage"] is False and c["luksGeneration"] == "luks2"))
PY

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
# the installer runs this as root before the first login: nothing may appear
# in the new home, or the seed cannot write into it
mkdir -p "$T/root2/home/new" "$T/root2/usr/share/omaxian/home-template/.config/omarchy"
printf '%s\n' '{"bar":{"layout":{"right":[]}},"plugins":[]}' > "$T/root2/usr/share/omaxian/home-template/.config/omarchy/shell.json"
python3 packages/omaxian-session/files/usr/libexec/omaxian/enable-community-plugins \
  --source "$T/srcplug" --root "$T/root2" --user new --also-template demo.plugin >/dev/null 2>&1
[ -z "$(ls -A "$T/root2/home/new")" ] && ok "an unseeded home is left untouched" || bad "unseeded home was written to"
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

# the real curses screen, in a pty: draw, search, select, install, wait, quit
printf '#!/bin/sh\necho "STUB $*"\n' > "$T/optional-stub"; chmod +x "$T/optional-stub"
OMAXIAN_THEME_COLORS=$T/colors.toml OMAXIAN_SHARE=$T/share OMAXIAN_OPTIONAL_BIN=$T/optional-stub TERM=xterm-256color \
  python3 - packages/omaxian-firstboot/files/usr/bin/omaxian-optional-tui <<'PY' && ok "TUI in a terminal: search, select, install, quit" || bad "tui in a terminal"
import fcntl, os, pty, select, signal, struct, sys, termios, time
def run(steps, rows=24, cols=80):
    pid, fd = pty.fork()
    if pid == 0:
        fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", rows, cols, 0, 0))
        os.execv(sys.executable, [sys.executable, sys.argv[1]])
    out = b""
    def wait(text):
        nonlocal out
        end = time.time() + 10
        while text not in out:
            assert time.time() < end, (text, out[-1500:])
            if select.select([fd], [], [], 0.1)[0]:
                out += os.read(fd, 65536)
        out = out.split(text, 1)[1]
    try:
        for expect, keys in steps:
            wait(expect); os.write(fd, keys)
        end = time.time() + 10
        while True:
            done, status = os.waitpid(pid, os.WNOHANG)
            if done: return os.waitstatus_to_exitcode(status)
            assert time.time() < end, "did not exit"
            if select.select([fd], [], [], 0.1)[0]:
                try: os.read(fd, 65536)
                except OSError: pass
    except BaseException:
        os.kill(pid, signal.SIGKILL); raise
# q quits while the search is empty
assert run([(b"selected", b"q")]) == 0
# j, k and q reach the search (curses repaints only the changed cells, so
# look for the last typed letter followed by the rest of the hint); Esc quits
assert run([(b"selected", b"jkq"), (b"q    space select", b"\x1b")]) == 0
# select the filtered row, install it, the result stays until Enter
assert run([(b"selected", b"cursor"), (b"r    space select", b" "), (b"*", b"\r"),
            (b"STUB install cursor", b""), (b"Press Enter to close.", b"\r")]) == 0
PY

# shell pin checks against a fixture
FIX=$T/shell
mkdir -p "$FIX/community-plugins/mirecad.omakeepick"
echo v1.3.5 > "$FIX/version"
pin() { mkdir -p "$FIX/community-apps/$1"; printf 'url=https://github.com/aozora/omaxian/releases/download/%s/%s.tar.gz\n' "$2" "$1" > "$FIX/community-apps/$1/.omaxian-prebuilt"; }
pin omarchy-local-ai apps-7e6fa9d
pin omarchy-meeting-recorder apps-71581d4
pin omareel apps-aa86863
pin omawrite apps-edd1897
pin folio apps-7e6fa9d
pin fantasi apps-edd1897
pin flowtunes apps-edd1897
pin checkmate apps-edd1897
for a in aether cards hype monologue omacut omaview plain; do pin "$a" apps-8dd1b71; done
pin omacalc apps-93d0514
pin signed apps-93d0514
printf '%s\n' '(upstream commit `1519191`, v0.25.0, pinned in' > "$FIX/community-apps/omarchy-local-ai/README.md"
printf '%s\n' 'Port of omawrite 0.7.9' > "$FIX/community-apps/omawrite/README.md"
mkdir -p "$FIX/community-apps/disktree" "$FIX/community-apps/omamail"
echo 0.15.2 > "$FIX/community-apps/omamail/.omaxian-upstream-version"
printf '%s\n' 'version = "1.6.0"' > "$FIX/community-apps/disktree/Cargo.toml"
printf '%s\n' 'a1d24b2bf3b225e26903838e8ca898f7885b5b83' > "$FIX/community-apps/disktree/.omaxian-upstream-commit"
printf '%s\n' '{"id":"mirecad.omakeepick","name":"OmaKeePick","version":"0.1.10"}' > "$FIX/community-plugins/mirecad.omakeepick/manifest.json"
printf '%s\n' '062056123f10714bd7186b775ba912bcf7e7c11d' > "$FIX/community-plugins/mirecad.omakeepick/.omaxian-upstream-commit"
OMAXIAN_SHELL_COMMIT=0123456789012345678901234567890123456789 bash scripts/check-shell-pins.sh "$FIX" "$T/versions.txt" >/dev/null \
  && grep -qx 'omakeepick 0.1.10' "$T/versions.txt" \
  && grep -qx 'omarchy-local-ai 0.25.0' "$T/versions.txt" \
  && grep -qx 'disktree 1.6.0' "$T/versions.txt" \
  && grep -q 'shell-commit 0123456789012345678901234567890123456789' "$T/versions.txt" \
  && ok "shell pin check: v1.3.5, local-ai 0.25.0, disktree 1.6.0, OmaKeePick 0.1.10" || bad "shell pins"
echo 'url=https://github.com/aozora/omaxian/releases/download/apps-8dd1b71/omarchy-local-ai.tar.gz' > "$FIX/community-apps/omarchy-local-ai/.omaxian-prebuilt"
bash scripts/check-shell-pins.sh "$FIX" "$T/bad-pin" >/dev/null 2>&1 && bad "wrong local-ai release accepted" || ok "local-ai must be apps-7e6fa9d"
printf 'url=https://github.com/aozora/omaxian/releases/download/apps-7e6fa9d/omarchy-local-ai.tar.gz\n' > "$FIX/community-apps/omarchy-local-ai/.omaxian-prebuilt"
echo v1.3.4 > "$FIX/version"
bash scripts/check-shell-pins.sh "$FIX" "$T/nope" >/dev/null 2>&1 && bad "shell pin accepted v1.3.4" || ok "shell pin rejects anything but v1.3.5"

# prebuild keeps a supplied binary and replaces the compiler installer
PK=$T/stage/mirecad.omakeepick
mkdir -p "$PK/bin" "$PK/daemon"
printf '%s\n' '{"id":"mirecad.omakeepick","name":"OmaKeePick","version":"0.1.10"}' > "$PK/manifest.json"
printf '%s\n' '062056123f10714bd7186b775ba912bcf7e7c11d' > "$PK/.omaxian-upstream-commit"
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
# disktree 1.6.0: no upstream binary, host installs a supplied binary and does not compile
DT=$T/disktree-src
mkdir -p "$DT/packaging" "$DT/assets" "$DT/omaxian"
printf '%s\n' 'version = "1.6.0"' > "$DT/Cargo.toml"
printf '%s\n' 'a1d24b2bf3b225e26903838e8ca898f7885b5b83' > "$DT/.omaxian-upstream-commit"
printf '%s\n' '<svg xmlns="http://www.w3.org/2000/svg"/>' > "$DT/assets/disktree.svg"
printf '%s\n' '[Desktop Entry]' 'Exec=@BINDIR@/disktree' 'X-AppVersion=@VERSION@' > "$DT/packaging/disktree.desktop.in"
printf '%s\n' 'for_window [class="disktree"] floating enable' > "$DT/omaxian/i3-disktree.conf"
printf '%s\n' '#!/bin/sh' 'echo disktree 1.6.0' > "$T/fake-disktree"
chmod 755 "$T/fake-disktree"
OMAXIAN_DISKTREE_BIN=$T/fake-disktree bash scripts/prebuild-disktree.sh "$DT" "$T/dhome" >"$T/dt.log"
grep -q '^>> sha256 ok' "$T/dt.log" \
  && grep -q 'X-AppVersion=1.6.0' "$T/dhome/.local/share/applications/disktree.desktop" \
  && "$T/dhome/.local/bin/disktree" | grep -q '1.6.0' \
  && ! grep -q 'cargo' "$T/dt.log" \
  && ok "disktree 1.6.0 is installed from a host binary, not compiled here" || { bad "disktree prebuild"; cat "$T/dt.log"; }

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
