#!/bin/bash
# omaxian-base: zram swap sizing and the memory/ntsync settings.
cd "$(dirname "$0")/.."; B=packages/omaxian-base; n=0; f=0
ok() { echo "ok   $*"; n=$((n+1)); }; ko() { echo "FAIL $*"; f=$((f+1)); }
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
I=$B/debian/omaxian-base.omaxian-zram.init
sh -n $I && ok "init script syntax" || ko "syntax"
plan() { # MemTotal-KiB expected
	printf 'MemTotal:       %s kB\n' "$1" > "$W/meminfo"
	# the LSB functions are not needed for "plan"; skip where they are missing
	got=$(OMX_ZRAM_DEFAULTS=/dev/null OMX_MEMINFO="$W/meminfo" sh $I plan)
	[ "$got" = "$2" ] && ok "$1 kB: $got" || ko "$1 kB: got '$got', want '$2'"
}
plan 3932160  "size_mib=3840 algorithm=zstd swappiness=100"
plan 8060928  "size_mib=7872 algorithm=zstd swappiness=100"
plan 12582912 "size_mib=6144 algorithm=zstd swappiness=default"
plan 65011712 "size_mib=8192 algorithm=zstd swappiness=default"
grep -qx 'vm.swappiness = 1' $B/files/usr/lib/sysctl.d/99-omaxian-memory.conf && ok "sysctl" || ko "sysctl"
grep -qx ntsync $B/files/etc/modules-load.d/omaxian-ntsync.conf && ok "ntsync module" || ko "ntsync"
grep -q 'dh_installinit --name=omaxian-zram --no-start' $B/debian/rules && ok "init installed" || ko "rules"
grep -q 'update-rc.d omaxian-zram defaults' packages/omaxian-calamares-settings/files/etc/calamares/modules/shellprocess-rc.conf && ok "installer enables zram" || ko "installer"
echo "--- $n passed, $f failed"; [ $f = 0 ]
