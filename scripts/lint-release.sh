#!/bin/bash
# Pre-publish lint for a release: run before any upload (publish-r2.sh calls it
# for DRY_RUN=0 and for credentialed dry runs) or by hand (make lint-release).
# Each rule prints PASS/FAIL/SKIP; the script exits 1 on any FAIL.
#   1 pool: no local pool file may exist remotely under the same name with other bytes
#   2 deletes: no "sync --delete" on dists/pool in publish-r2.sh; no delete in an aws dry run
#   3 glibc: no staged binary (repo debs, community-apps cache) needs glibc > OMAXIAN_GLIBC_MAX
#   4 codename: VERSION_CODENAME quoting in build-packages.sh matches the checks and the built deb
#   5 community deps: check-community-deps.sh on the shell source
#   6 VM waits: every r20 harness wait for R20_*_DONE is at least LINT_MIN_WAIT_S (900 s)
# Reads only: the public apt URL (APT_PUBLIC_URL) and, when R2 credentials are in
# the environment, a read-only aws listing / sync --dryrun. Never uploads or deletes.
# Overrides for tests: LINT_RULES ("1 2 3 4 5 6"), PUBLISH_SCRIPT, WRITER, CHECKERS,
# HARNESS_DIR, LINT_GLIBC_PATHS, OMX_SRC, LINT_REMOTE=0 (skip network rules 1 and 2b).
. "$(dirname "$0")/lib.sh"
need python3 curl
RULES=${LINT_RULES:-1 2 3 4 5 6}
APT_PUBLIC_URL=${APT_PUBLIC_URL:-https://apt.omaxian.org}
APT_BUCKET=${APT_BUCKET:-omaxian-apt}
PUBLISH_SCRIPT=${PUBLISH_SCRIPT:-$TOPDIR/scripts/publish-r2.sh}
WRITER=${WRITER:-$TOPDIR/scripts/build-packages.sh}
CHECKERS=${CHECKERS:-$TOPDIR/scripts/check-present.sh $TOPDIR/tools/diag/r20/media/common.sh}
HARNESS_DIR=${HARNESS_DIR:-$TOPDIR/tools/diag/r20}
MIN_WAIT=${LINT_MIN_WAIT_S:-900}
OMX_SRC=${OMX_SRC:-${BUILDDIR:-$TOPDIR/build}/src/omaxian}
LINT_REMOTE=${LINT_REMOTE:-1}
nfail=0
pass() { printf 'LINT PASS  %s\n' "$*"; }
fail() { printf 'LINT FAIL  %s\n' "$*"; nfail=$((nfail+1)); }
skip() { printf 'LINT SKIP  %s\n' "$*"; }
on() { case " $RULES " in *" $1 "*) return 0 ;; esac; return 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
have_aws() { [ -n "${R2_ACCESS_KEY_ID:-}" ] && [ -n "${R2_SECRET_ACCESS_KEY:-}" ] && [ -n "${R2_ENDPOINT:-}" ] && command -v aws >/dev/null; }
s3() { AWS_ACCESS_KEY_ID="$R2_ACCESS_KEY_ID" AWS_SECRET_ACCESS_KEY="$R2_SECRET_ACCESS_KEY" AWS_DEFAULT_REGION=auto aws s3 --endpoint-url "$R2_ENDPOINT" "$@"; }

# 1 pool files vs the published archive
if on 1; then
	if [ "$LINT_REMOTE" != 1 ]; then skip "1 pool: remote check disabled (LINT_REMOTE=0)"
	elif [ ! -d "${LOCALREPO:-}/pool" ]; then fail "1 pool: no \$LOCALREPO/pool (${LOCALREPO:-unset})"
	else
		: > "$T/idx"
		for p in $(curl -fsS --max-time 30 "$APT_PUBLIC_URL/dists/$OMAXIAN_APT_SUITE/Release" 2>/dev/null | awk '/^SHA256:/{s=1;next} /^[^ ]/{s=0} s && $3 ~ /\/Packages$/ {print $3}'); do
			curl -fsS --max-time 60 "$APT_PUBLIC_URL/dists/$OMAXIAN_APT_SUITE/$p" >> "$T/idx" 2>/dev/null; echo >> "$T/idx"
		done
		awk '/^Filename:/{f=$2} /^SHA256:/{print f"\t"$2}' "$T/idx" | sort -u > "$T/remote.sha"
		bad=0; n=0; nidx=0; nnew=0
		while IFS= read -r -d '' f; do
			rel=${f#"$LOCALREPO"/}; n=$((n+1)); h=$(sha256sum < "$f" | cut -d' ' -f1)
			r=$(awk -F'\t' -v k="$rel" '$1==k{print $2; exit}' "$T/remote.sha")
			if [ -n "$r" ]; then nidx=$((nidx+1)); [ "$r" = "$h" ] || { fail "1 pool: $rel differs from the published index (remote $r, local $h)"; bad=1; }; continue; fi
			# not in the current index: an older release may still hold that name in the pool
			code=$(curl -sS -o "$T/remote.deb" -w '%{http_code}' --max-time 300 "$APT_PUBLIC_URL/$rel" 2>/dev/null)
			case "$code" in
				404) nnew=$((nnew+1)) ;;
				200) cmp -s "$T/remote.deb" "$f" || { fail "1 pool: $rel exists remotely with different bytes (remote $(sha256sum < "$T/remote.deb" | cut -c1-16)…, local ${h:0:16}…)"; bad=1; } ;;
				*) fail "1 pool: $rel: unexpected HTTP $code from $APT_PUBLIC_URL"; bad=1 ;;
			esac
		done < <(find "$LOCALREPO/pool" -type f -name '*.deb' -print0)
		[ $bad = 0 ] && pass "1 pool: $n local debs, $nidx match the published index, $((n-nidx-nnew)) same-name files identical, $nnew new"
	fi
fi

# 2 deletes
if on 2; then
	if grep -nE '\bsync\b.*(dists|pool).*--delete|--delete.*(dists|pool)' "$PUBLISH_SCRIPT" | grep -v '^\s*#' | grep -vE '^[0-9]+:\s*#' > "$T/del"; then
		fail "2 deletes: $(basename "$PUBLISH_SCRIPT") uses sync --delete on dists/pool: $(tr '\n' ' ' < "$T/del")"
	else
		pass "2 deletes: no sync --delete on dists/pool in $(basename "$PUBLISH_SCRIPT")"
	fi
	if [ "$LINT_REMOTE" != 1 ] || ! have_aws; then skip "2 deletes: aws dry run (needs R2_* and aws; static rule above still applies)"
	elif [ ! -d "${LOCALREPO:-}/pool" ]; then fail "2 deletes: no \$LOCALREPO"
	else
		{ s3 sync --dryrun "$LOCALREPO/pool" "s3://$APT_BUCKET/pool"; s3 sync --dryrun "$LOCALREPO/dists" "s3://$APT_BUCKET/dists"; } > "$T/dry" 2>&1 || { fail "2 deletes: aws dry run failed: $(tail -2 "$T/dry" | tr '\n' ' ')"; }
		if grep -q 'delete:' "$T/dry"; then fail "2 deletes: aws dry run would delete: $(grep 'delete:' "$T/dry" | sed 's/.*delete: //' | tr '\n' ' ')"
		else pass "2 deletes: aws dry run of pool + dists has no delete ($(grep -c 'upload:' "$T/dry") uploads)"; fi
	fi
fi

# 3 glibc
if on 3; then
	paths=${LINT_GLIBC_PATHS:-}
	if [ -z "$paths" ]; then
		[ -d "${LOCALREPO:-}/pool" ] && paths="$(find "$LOCALREPO/pool" -name '*.deb' | sort | tr '\n' ' ')"
		[ -d "${BUILDDIR:-$TOPDIR/build}/cache/community-apps/home" ] && paths="$paths ${BUILDDIR:-$TOPDIR/build}/cache/community-apps/home"
	fi
	if [ -z "${paths// /}" ]; then fail "3 glibc: nothing to scan (set LOCALREPO)"
	elif bash "$TOPDIR/scripts/check-glibc.sh" $paths > "$T/glibc" 2>&1; then pass "3 glibc: $(sed 's/\x1b\[[0-9;]*m//g' "$T/glibc" | grep -o '[0-9]* dynamic ELF.*' | tail -1)"
	else fail "3 glibc: $(sed 's/\x1b\[[0-9;]*m//g' "$T/glibc" | grep -E '^!!' | sed 's/^!! //' | tr '\n' ';')"; fi
fi

# 4 VERSION_CODENAME quoting: writer vs checks vs the built omaxian-base deb
if on 4; then
	python3 - "$WRITER" $CHECKERS > "$T/q" <<'PY' || true
import re, sys
writer, checkers = sys.argv[1], sys.argv[2:]
w = [l.strip() for l in open(writer) if re.match(r'\s*VERSION_CODENAME=', l)]
if not w: print("FAIL no VERSION_CODENAME= line in " + writer); sys.exit()
wq = {l.split("=", 1)[1].startswith('"') for l in w}
if len(wq) > 1: print("FAIL writer is inconsistent: " + " | ".join(w)); sys.exit()
wq = wq.pop(); bad = []; n = 0
for c in checkers:
    for i, l in enumerate(open(c), 1):
        for m in re.finditer(r"VERSION_CODENAME=(\\?\"?)([A-Za-z0-9.~_-]+|\$)", l):
            n += 1
            if bool(m.group(1)) != wq: bad.append("%s:%d" % (c.rsplit("/", 1)[-1], i))
print(("FAIL writer %s, checks expect the other form at %s" % ("quoted" if wq else "unquoted", ", ".join(bad))) if bad
      else "PASS writer %s, %d check pattern(s) agree" % ("quoted" if wq else "unquoted", n))
PY
	r=$(cat "$T/q")
	case "$r" in PASS*) pass "4 codename: ${r#PASS }" ;; *) fail "4 codename: ${r#FAIL }" ;; esac
	deb=$(ls "${LOCALREPO:-/nonexistent}"/pool/main/o/omaxian-base/omaxian-base_*_all.deb 2>/dev/null | sort -V | tail -1)
	if [ -n "$deb" ]; then
		mkdir -p "$T/base"; dpkg-deb -x "$deb" "$T/base"
		bad=""; for f in etc/omaxian-release usr/lib/os-release; do grep -qx "VERSION_CODENAME=$OMAXIAN_CODENAME_ID" "$T/base/$f" || bad="$bad $f($(grep VERSION_CODENAME= "$T/base/$f"))"; done
		[ -z "$bad" ] && pass "4 codename: $(basename "$deb") writes VERSION_CODENAME=$OMAXIAN_CODENAME_ID unquoted" || fail "4 codename: $(basename "$deb"):$bad"
	fi
fi

# 5 community-app apt deps
if on 5; then
	if [ ! -d "$OMX_SRC/community-apps" ]; then fail "5 community deps: no shell source at $OMX_SRC (set OMX_SRC)"
	elif bash "$TOPDIR/scripts/check-community-deps.sh" "$OMX_SRC" > "$T/cd" 2>&1; then pass "5 community deps: $(tail -1 "$T/cd" | sed 's/\x1b\[[0-9;]*m//g')"
	else fail "5 community deps: $(sed 's/\x1b\[[0-9;]*m//g' "$T/cd" | tr '\n' ' ')"; fi
fi

# 6 VM harness waits for R20_*_DONE: steps x sleep >= MIN_WAIT
if on 6; then
	python3 - "$MIN_WAIT" "$HARNESS_DIR"/*.sh > "$T/w" <<'PY' || true
import re, sys
minw, files = int(sys.argv[1]), sys.argv[2:]
bad, n = [], 0
for f in files:
    for i, l in enumerate(open(f), 1):
        if "R20_" not in l or "seq" not in l or "_DONE" not in l: continue
        m = re.search(r"seq\s+\$\(\(\s*(\d+)\s*\*|seq\s+(\d+)\)", l)
        s = re.search(r"(?:\bz|\bsleep)\s+(\d+)\s*;\s*done", l)
        if not m or not s:
            bad.append("%s:%d (cannot read the wait)" % (f.rsplit("/", 1)[-1], i)); continue
        steps = int(m.group(1) or m.group(2)); total = steps * int(s.group(1)); n += 1
        if total < minw: bad.append("%s:%d waits %d s" % (f.rsplit("/", 1)[-1], i, total))
print(("FAIL " + "; ".join(bad) + " (< %d s)" % minw) if bad else "PASS %d R20 check wait(s), all >= %d s" % (n, minw))
PY
	r=$(cat "$T/w")
	case "$r" in PASS*) pass "6 VM waits: ${r#PASS }" ;; *) fail "6 VM waits: ${r#FAIL }" ;; esac
fi

if [ $nfail = 0 ]; then echo "LINT RESULT: PASS"; exit 0; fi
echo "LINT RESULT: FAIL ($nfail rule(s))"; exit 1
