#!/bin/bash
# shot.sh <vm> <tag> -> build/round20/shots/<vm>-<tag>.png
TOPDIR=${TOPDIR:-$(cd "$(dirname "$0")/../../.." && pwd)}; SUDO=${SUDO-sudo}  # SUDO= (empty) when /dev/kvm and build/round20 are usable without root
cd "$TOPDIR"; mkdir -p build/round20/shots; o=build/round20/shots/$1-$2
timeout 20 $SUDO python3 tools/qmon.py build/round20/$1.mon screendump /tmp/$1-$2.ppm >/dev/null; $SUDO chmod 644 /tmp/$1-$2.ppm
timeout 20 python3 -c "from PIL import Image; Image.open('/tmp/$1-$2.ppm').save('$o.png')"; $SUDO rm -f /tmp/$1-$2.ppm
