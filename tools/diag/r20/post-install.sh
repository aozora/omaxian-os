#!/bin/bash
# post-install.sh <vm> <base|full> <uefi|bios>: stop live VM, boot installed disk,
# log in as tester, press Super+Shift+F (file manager), run check.sh from R20TEST.
z() { sleep $(( $1 * ${SLOW:-1} )); }
TOPDIR=${TOPDIR:-$(cd "$(dirname "$0")/../../.." && pwd)}; SUDO=${SUDO-sudo}  # SUDO= (empty) when /dev/kvm and build/round20 are usable without root
cd "$TOPDIR"; V=$1 FL=$2 FW=${3:-uefi}; D=build/round20
Q() { timeout 30 $SUDO python3 tools/qmon.py $D/$V.mon "$@" >/dev/null; }
shot() { bash tools/diag/r20/shot.sh $V "$1"; }
ser() { $SUDO cat $D/$V.serial.log | tr -d '\r'; }
Q hmp quit; z 3; while pgrep -f "qemu-system.*$V.qcow2" >/dev/null; do z 2; done
$SUDO cp $D/$V.serial.log $D/$V.live.serial.log; $SUDO rm -f $D/$V.serial.log
bash tools/diag/r20/vm.sh $V $FL $FW disk; z 75; shot greeter
Q type 'Omx-test-2026\n'; z 60; shot desktop
Q sendkey meta_l-shift-f; z 8; shot superShiftF
Q sendkey meta_l-ret; z 5
Q type 'sudo mount /dev/sr0 /mnt; sudo bash /mnt/check.sh\n'; z 4; Q type 'Omx-test-2026\n'
for i in $(seq $(( 180 * ${SLOW:-1} ))); do ser | grep -q R20_INSTALLED_DONE && break; z 5; done
ser | grep -q R20_INSTALLED_DONE && echo CHECK_DONE || echo CHECK_TIMEOUT; shot check
