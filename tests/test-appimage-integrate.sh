#!/bin/bash
# omaxian-user-firstrun against a fake Gear Lever that behaves like the real one
# (4.6.2): a file identical to one already in ~/AppImages is "already
# integrated" (exit 0, nothing done); otherwise it moves the file to
# ~/AppImages/<name>.appimage and writes a menu entry with TryExec.
cd "$(dirname "$0")/.." || exit 1
S=$PWD/packages/omaxian-firstboot/files/usr/bin/omaxian-user-firstrun
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
pass=0; fail=0
ok() { echo "ok   $*"; pass=$((pass+1)); }; bad() { echo "FAIL $*"; fail=$((fail+1)); }
mkdir -p "$T/bin"
cat > "$T/bin/flatpak" <<'STUB'
#!/bin/bash
[ "$1" = info ] && exit 0
[ "$3" = --integrate ] || exit 1
[ -n "${GL_FAIL:-}" ] && exit 1
f=$4; dir=$HOME/AppImages; apps=$HOME/.local/share/applications; mkdir -p "$dir" "$apps"
for o in "$dir"/*; do [ -f "$o" ] && cmp -s "$o" "$f" && { echo 'This AppImage is already integrated'; exit 0; }; done
n=$(sed -n 's/^# name=//p' "$f"); mv "$f" "$dir/$n.appimage"
printf '[Desktop Entry]\nType=Application\nName=%s\nTryExec=%s\nExec=%s\n' "$n" "$dir/$n.appimage" "$dir/$n.appimage" > "$apps/$n.desktop"
STUB
chmod +x "$T/bin/flatpak"
setup() { # fresh root and home
	rm -rf "$T/root" "$T/home"; mkdir -p "$T/root/usr/share/omaxian" "$T/root/var/lib/omaxian/appimages/shotcut" "$T/home"
	printf 'shotcut\t-\tgithub\tx|y\toptional\t-\tShotcut\n' > "$T/root/usr/share/omaxian/appimages.manifest"
	echo shotcut > "$T/root/var/lib/omaxian/optional-appimages.list"
	printf '#!/bin/sh\n# name=shotcut\nexit 1\n' > "$T/root/var/lib/omaxian/appimages/shotcut/Shotcut-26.AppImage"
}
run() { HOME=$T/home XDG_DATA_HOME= XDG_CACHE_HOME= PATH="$T/bin:$PATH" OMAXIAN_FB_ROOT=$T/root OMAXIAN_FIRSTRUN_STDOUT=1 bash "$S" >"$T/out" 2>&1; }
A=$T/home/AppImages; E=$T/home/.local/share/applications
integrated() { [ -f "$E/shotcut.desktop" ] && [ -x "$A/shotcut.appimage" -o -f "$A/shotcut.appimage" ] && [ "$(ls "$A" | wc -l)" = 1 ] && [ ! -e "$E/omaxian-appimage-shotcut.desktop" ]; }

setup; OMAXIAN_FIRSTRUN_ONLY=shotcut run
integrated && ok "add-apps: integrated, one copy, menu entry" || { bad "add-apps"; cat "$T/out"; }
OMAXIAN_FIRSTRUN_ONLY=shotcut run
integrated && ok "add again: no duplicate" || bad "add again"

setup; OMAXIAN_FIRSTRUN_ONLY=shotcut GL_FAIL=1 run
[ -f "$A/Shotcut-26.AppImage" ] && [ -f "$E/omaxian-appimage-shotcut.desktop" ] && ok "Gear Lever fails: file kept with a plain menu entry" || bad "failure fallback"
run; integrated && ok "next run integrates it and drops the plain entry" || { bad "retry"; cat "$T/out"; }

# a 0.4.3 system: file copied, no entry, first run marked done
setup; mkdir -p "$A" "$T/home/.local/state/omaxian"
cp "$T/root/var/lib/omaxian/appimages/shotcut/Shotcut-26.AppImage" "$A/"
rm -r "$T/root/var/lib/omaxian/appimages/shotcut"; date > "$T/home/.local/state/omaxian/user-firstrun.done"
run; integrated && ok "orphan from 0.4.3 repaired (no cache needed)" || { bad "repair"; cat "$T/out"; }
rm "$E/shotcut.desktop"; run
[ ! -e "$E/shotcut.desktop" ] && ok "repair runs only once" || bad "repair repeats"
echo "$pass passed, $fail failed"; [ $fail = 0 ]
