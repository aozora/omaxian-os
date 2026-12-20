#!/bin/bash
# scripts/lint-release.sh: each rule passes on a good fixture and fails on a bad one.
# Offline: the "published archive" is a local http.server on 127.0.0.1.
set -u
cd "$(dirname "$0")/.."
pass=0; fail=0
ok() { echo "ok   $*"; pass=$((pass+1)); }
bad() { echo "FAIL $*"; fail=$((fail+1)); }
T=$(mktemp -d); SRV=""; trap '[ -n "$SRV" ] && kill $SRV 2>/dev/null; rm -rf "$T"' EXIT
L() { env -u R2_ACCESS_KEY_ID -u R2_SECRET_ACCESS_KEY -u R2_ENDPOINT "$@" bash scripts/lint-release.sh > "$T/out" 2>&1; }
has() { grep -q "$1" "$T/out"; }
. config/build.conf; S=$OMAXIAN_APT_SUITE

# rule 1: pool bytes vs a fake published archive
mkdir -p "$T/repo/pool/main/x/same" "$T/repo/pool/main/x/old" "$T/repo/pool/main/x/new" "$T/pub/dists/$S/main/binary-amd64" "$T/pub/pool/main/x/old"
echo same > "$T/repo/pool/main/x/same/same_1_all.deb"; echo local-old > "$T/repo/pool/main/x/old/old_1_all.deb"; echo new > "$T/repo/pool/main/x/new/new_1_all.deb"
mkdir -p "$T/pub/pool/main/x/same"; cp "$T/repo/pool/main/x/same/same_1_all.deb" "$T/pub/pool/main/x/same/"
printf 'Package: same\nFilename: pool/main/x/same/same_1_all.deb\nSHA256: %s\n\n' "$(sha256sum < "$T/repo/pool/main/x/same/same_1_all.deb" | cut -d' ' -f1)" > "$T/pub/dists/$S/main/binary-amd64/Packages"
printf 'Suite: %s\nSHA256:\n 0000 1 main/binary-amd64/Packages\n' "$S" > "$T/pub/dists/$S/Release"
cp "$T/repo/pool/main/x/old/old_1_all.deb" "$T/pub/pool/main/x/old/"
PORT=$(python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')
( cd "$T/pub" && exec python3 -m http.server "$PORT" --bind 127.0.0.1 ) >/dev/null 2>&1 & SRV=$!
for i in $(seq 50); do curl -fsS -o /dev/null "http://127.0.0.1:$PORT/dists/$S/Release" 2>/dev/null && break; sleep 0.1; done
L LINT_RULES=1 LOCALREPO="$T/repo" APT_PUBLIC_URL="http://127.0.0.1:$PORT" && has 'PASS  1 pool: 3 local debs, 1 match the published index, 1 same-name files identical, 1 new' \
	&& ok "rule 1 passes: indexed match, identical same-name file, new file" || { bad "rule 1 pass"; cat "$T/out"; }
echo remote-old-different > "$T/pub/pool/main/x/old/old_1_all.deb"
L LINT_RULES=1 LOCALREPO="$T/repo" APT_PUBLIC_URL="http://127.0.0.1:$PORT"; rc=$?
[ $rc = 1 ] && has 'FAIL  1 pool: pool/main/x/old/old_1_all.deb exists remotely with different bytes' && has 'LINT RESULT: FAIL' \
	&& ok "rule 1 fails on a same-name pool file with other bytes" || { bad "rule 1 fail"; cat "$T/out"; }
echo changed > "$T/repo/pool/main/x/same/same_1_all.deb"
L LINT_RULES=1 LOCALREPO="$T/repo" APT_PUBLIC_URL="http://127.0.0.1:$PORT"; has 'FAIL  1 pool: pool/main/x/same/same_1_all.deb differs from the published index' \
	&& ok "rule 1 fails when the published Packages hash differs" || { bad "rule 1 index"; cat "$T/out"; }

# rule 2: sync --delete on dists/pool
L LINT_RULES=2 LINT_REMOTE=0 && has 'PASS  2 deletes: no sync --delete' && ok "rule 2 passes on publish-r2.sh" || { bad "rule 2 pass"; cat "$T/out"; }
sed 's#"s3://$APT_BUCKET/dists" --cache-control "public, max-age=300"#& --delete#' scripts/publish-r2.sh > "$T/publish.sh"
grep -q 'max-age=300" --delete' "$T/publish.sh" || bad "rule 2 fixture not built"
L LINT_RULES=2 LINT_REMOTE=0 PUBLISH_SCRIPT="$T/publish.sh"; [ $? = 1 ] && has 'FAIL  2 deletes:.*uses sync --delete on dists/pool' \
	&& ok "rule 2 fails on sync --delete of dists" || { bad "rule 2 fail"; cat "$T/out"; }

# rule 3: glibc (any host ELF needs more than glibc 2.0 and less than 99)
B=$(command -v ls)
L LINT_RULES=3 LINT_GLIBC_PATHS="$B" OMAXIAN_GLIBC_MAX=99.0 && has 'PASS  3 glibc' && ok "rule 3 passes under the limit" || { bad "rule 3 pass"; cat "$T/out"; }
L LINT_RULES=3 LINT_GLIBC_PATHS="$B" OMAXIAN_GLIBC_MAX=2.0; [ $? = 1 ] && has 'FAIL  3 glibc:.*needs GLIBC_' && ok "rule 3 fails above the limit" || { bad "rule 3 fail"; cat "$T/out"; }

# rule 4: codename quoting
L LINT_RULES=4 && has 'PASS  4 codename: writer unquoted' && ok "rule 4 passes on the tree" || { bad "rule 4 pass"; cat "$T/out"; }
sed 's/^VERSION_CODENAME=\$OMAXIAN_CODENAME_ID$/VERSION_CODENAME="$OMAXIAN_CODENAME_ID"/' scripts/build-packages.sh > "$T/writer.sh"
grep -q '^VERSION_CODENAME="' "$T/writer.sh" || bad "rule 4 fixture not built"
L LINT_RULES=4 WRITER="$T/writer.sh"; [ $? = 1 ] && has 'FAIL  4 codename: writer quoted, checks expect the other form at check-present.sh' \
	&& ok "rule 4 fails when the writer quotes VERSION_CODENAME" || { bad "rule 4 fail"; cat "$T/out"; }

# rule 5: community deps (fake shell source)
mkdir -p "$T/omx/community-apps/a" "$T/omx/community-plugins"
echo '{"apt": []}' > "$T/omx/community-apps/a/omaxian.deps.json"
L LINT_RULES=5 OMX_SRC="$T/omx" && has 'PASS  5 community deps' && ok "rule 5 passes without missing deps" || { bad "rule 5 pass"; cat "$T/out"; }
echo '{"apt": ["omaxian-no-such-package"]}' > "$T/omx/community-apps/a/omaxian.deps.json"
L LINT_RULES=5 OMX_SRC="$T/omx"; [ $? = 1 ] && has 'FAIL  5 community deps:.*omaxian-no-such-package' && ok "rule 5 fails on a missing dep" || { bad "rule 5 fail"; cat "$T/out"; }

# rule 6: VM waits
L LINT_RULES=6 && has 'PASS  6 VM waits: 3 R20 check wait(s), all >= 900 s' && ok "rule 6 passes on tools/diag/r20" || { bad "rule 6 pass"; cat "$T/out"; }
mkdir -p "$T/h"; sed 's/seq \$(( 180 \*/seq $(( 60 */' tools/diag/r20/post-install.sh > "$T/h/post-install.sh"
L LINT_RULES=6 HARNESS_DIR="$T/h"; [ $? = 1 ] && has 'FAIL  6 VM waits: post-install.sh:[0-9]* waits 300 s' && ok "rule 6 fails on a 5-minute wait" || { bad "rule 6 fail"; cat "$T/out"; }

# publish-r2.sh runs the lint before any upload
grep -n 'lint-release.sh' scripts/publish-r2.sh | grep -q . && [ "$(grep -n 'lint-release.sh' scripts/publish-r2.sh | head -1 | cut -d: -f1)" -lt "$(grep -n '"\${S3\[@\]}"' scripts/publish-r2.sh | head -1 | cut -d: -f1)" ] \
	&& ok "publish-r2.sh calls lint-release.sh before the first upload" || bad "publish wiring"

# rule 7: shell pins written into the checks
mkdir -p "$T/pins"
printf 'want_grep /etc/x "shell-commit %s" c\nwant_grep /etc/y %s v\n' "$OMAXIAN_SHELL_COMMIT" "'OMAXIAN_SHELL=\"${OMAXIAN_SHELL_REF//./\\.}\"'" > "$T/pins/check-a.sh"
L LINT_RULES=7 PINS_DIR="$T/pins" && has 'PASS  7 shell pins: 2 literal' && ok "rule 7 passes on matching pins" || { bad "rule 7 pass"; cat "$T/out"; }
printf 'want_grep /etc/x "shell-commit %040d" c\n' 0 > "$T/pins/check-b.sh"
L LINT_RULES=7 PINS_DIR="$T/pins"; [ $? = 1 ] && has 'FAIL  7 shell pins:.*check-b.sh:1 has 0000' && ok "rule 7 fails on a stale commit" || { bad "rule 7 commit"; cat "$T/out"; }
printf '[ "$got" = "v0.0.1" ] || die x\n' > "$T/pins/check-b.sh"
L LINT_RULES=7 PINS_DIR="$T/pins"; [ $? = 1 ] && has 'FAIL  7 shell pins:.*has v0.0.1' && ok "rule 7 fails on a stale version" || { bad "rule 7 version"; cat "$T/out"; }

# mkdeb <out.deb> <package> <tree>
mkdeb() {
	mkdir -p "$3/DEBIAN" "${1%/*}"
	printf 'Package: %s\nVersion: 1\nArchitecture: all\nMaintainer: t <t@t>\nDescription: t\n' "$2" > "$3/DEBIAN/control"
	( cd "$3" && find . -type f ! -path './DEBIAN/*' -printf '%P\0' | xargs -0 md5sum > DEBIAN/md5sums )
	dpkg-deb --root-owner-group -b "$3" "$1" >/dev/null
}

# rule 8: rootfs built from the packages in repo-local
mkdir -p "$T/t8/usr/share"; echo one > "$T/t8/usr/share/f"
mkdeb "$T/r8/pool/omaxian-x_1_all.deb" omaxian-x "$T/t8"
mkdir -p "$T/root8/var/lib/dpkg/info"; cp "$T/t8/DEBIAN/md5sums" "$T/root8/var/lib/dpkg/info/omaxian-x.md5sums"
L LINT_RULES=8 LOCALREPO="$T/r8" LINT_ROOTFS="$T/root8" && has 'PASS  8 rootfs: 1 omaxian' && ok "rule 8 passes on a matching rootfs" || { bad "rule 8 pass"; cat "$T/out"; }
echo "00000000000000000000000000000000  usr/share/f" > "$T/root8/var/lib/dpkg/info/omaxian-x.md5sums"
L LINT_RULES=8 LOCALREPO="$T/r8" LINT_ROOTFS="$T/root8"; [ $? = 1 ] && has 'FAIL  8 rootfs:.*omaxian-x' && ok "rule 8 fails on an outdated rootfs" || { bad "rule 8 fail"; cat "$T/out"; }
L LINT_RULES=8 LOCALREPO="$T/r8" LINT_ROOTFS="$T/none" && has 'SKIP  8 rootfs' && ok "rule 8 skips without a rootfs" || { bad "rule 8 skip"; cat "$T/out"; }

# rule 9: new login commands reach upgraded users
auto=usr/share/omaxian/home-template/.config/i3/scripts/i3_autostart
mkdir -p "$T/old9/${auto%/*}" "$T/new9/${auto%/*}" "$T/new9/etc/X11/Xsession.d"
echo 'omarchy-old &' > "$T/old9/$auto"
printf '# omarchy-comment\nomarchy-old &\nomarchy-new-thing &\n' > "$T/new9/$auto"
mkdeb "$T/prev9.deb" omaxian-session "$T/old9"; mkdeb "$T/new9a.deb" omaxian-session "$T/new9"
L LINT_RULES=9 LINT_PREV_DEB="$T/prev9.deb" LINT_NEW_DEB="$T/new9a.deb"; [ $? = 1 ] && has 'FAIL  9 upgrade hooks:.*omarchy-new-thing' && ! has omarchy-comment && ok "rule 9 fails on an unhooked new command" || { bad "rule 9 fail"; cat "$T/out"; }
L LINT_RULES=9 LINT_PREV_DEB="$T/prev9.deb" LINT_NEW_DEB="$T/new9a.deb" LINT_HOOK_WAIVE=omarchy-new-thing && has 'PASS  9' && ok "rule 9 accepts a waiver" || { bad "rule 9 waiver"; cat "$T/out"; }
echo '"$bin/omarchy-new-thing"' > "$T/new9/etc/X11/Xsession.d/80x"; mkdeb "$T/new9b.deb" omaxian-session "$T/new9"
L LINT_RULES=9 LINT_PREV_DEB="$T/prev9.deb" LINT_NEW_DEB="$T/new9b.deb" && has 'PASS  9 upgrade hooks: 1 new' && ok "rule 9 passes with a system hook" || { bad "rule 9 pass"; cat "$T/out"; }

mkdir -p "$T/rel/0.0.1/debs"; cp "$T/prev9.deb" "$T/rel/0.0.1/debs/omaxian-session_1_all.deb"
L LINT_RULES=9 LINT_RELEASES_DIR="$T/rel" OUTDIR="$T/rel/elsewhere" LINT_NEW_DEB="$T/new9b.deb" && has 'PASS  9 upgrade hooks: 1 new' && ok "rule 9 finds the previous release whatever OUTDIR is" || { bad "rule 9 releases dir"; cat "$T/out"; }

# rule 10: files owned by another user
mkdir -p "$T/own"; : > "$T/own/f"
L LINT_RULES=10 LINT_OWN_DIRS="$T/own" LINT_OWNER_UID="$(id -u)" && has 'PASS  10 ownership' && ok "rule 10 passes on own files" || { bad "rule 10 pass"; cat "$T/out"; }
L LINT_RULES=10 LINT_OWN_DIRS="$T/own" LINT_OWNER_UID=99999; [ $? = 1 ] && has 'FAIL  10 ownership' && ok "rule 10 fails on another owner" || { bad "rule 10 fail"; cat "$T/out"; }
echo "== $pass passed, $fail failed"
[ $fail = 0 ]
