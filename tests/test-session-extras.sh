#!/bin/bash
# omaxian-session extras: menu entries, welcome window hook, plugins wrapper.
# Hermetic (temporary HOME and stub commands; no X session needed).
set -u
cd "$(dirname "$0")/.."
P=packages/omaxian-session/files; X=$PWD/$P/usr/libexec/omaxian/session-extras
pass=0; fail=0
ok() { echo "ok   $*"; pass=$((pass+1)); }; ko() { echo "FAIL $*"; fail=$((fail+1)); }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT; mkdir -p "$T/bin"
H=$T/home; M=$H/.config/omarchy/extensions/omarchy-menu.jsonc
run() { env -u XDG_STATE_HOME HOME="$H" PATH="$T/bin:/usr/bin:/bin" OMAXIAN_CMDLINE="$T/cmdline" OMAXIAN_WELCOME_SETTLE=0 sh "$X" "$@"; }
# strip comments and trailing commas as the shell's MenuModel.js does
menu() { python3 - "$M" "$1" <<'PY'
import json, re, sys
t = open(sys.argv[1]).read()
t = re.sub(r"(?m)^\s*//[^\n]*(\n|$)", "", t); t = re.sub(r",(\s*[}\]])", r"\1", t)
d = json.loads(t); print(eval(sys.argv[2], {"d": d}))
PY
}

# --- menu
rm -rf "$H"; mkdir -p "$H"; run menu
[ "$(menu '",".join(sorted(d))')" = "setup.plugin.change,welcome" ] && ok "menu: new extension file" || ko "menu new ($(cat "$M" 2>&1))"
[ "$(menu 'd["setup.plugin.change"]["label"]')" = "Change installed plugins" ] \
	&& menu 'd["setup.plugin.change"]["action"]' | grep -q 'omaxian-plugins' && ok "menu: Change installed plugins -> omaxian-plugins" || ko "menu action"
rm -rf "$H"; mkdir -p "${M%/*}"
printf '// comment with a { brace\n{\n  // "personal": {"label":"x"},\n  "mine": {"label": "Mine", "action": "true"}\n}\n' > "$M"
run menu
[ "$(menu '",".join(sorted(d))')" = "mine,setup.plugin.change,welcome" ] && grep -q '^// comment with a { brace' "$M" \
	&& ok "menu: merged, user entries and comments kept" || ko "menu merge ($(cat "$M"))"
sed -i '/"welcome"/d' "$M"; run menu
! grep -q '"welcome"' "$M" && ok "menu: once per user (a deleted entry stays deleted)" || ko "menu re-added"
rm -f "$H/.local/state/omaxian/menu-extras.done"; run menu; run menu
[ "$(grep -c '"setup.plugin.change"' "$M")" = 1 ] && [ "$(grep -c '"welcome"' "$M")" = 1 ] && ok "menu: no duplicates" || ko "menu duplicates"

# --- welcome hook
printf '#!/bin/sh\nexit 0\n' > "$T/bin/i3-msg"; cp "$T/bin/i3-msg" "$T/bin/pgrep"
printf '#!/bin/sh\necho x >> %s/welcome.log; [ ! -e %s/welcome.fail ]\n' "$T" "$T" > "$T/bin/omaxian-welcome"; chmod +x "$T/bin/"*
shown() { if [ -e "$T/welcome.log" ]; then wc -l < "$T/welcome.log"; else echo 0; fi; }
rm -rf "$H"; mkdir -p "$H"; echo 'BOOT_IMAGE=x boot=live components' > "$T/cmdline"; run welcome
[ "$(shown)" = 0 ] && ok "welcome: not in the live session" || ko "welcome in live"
echo 'BOOT_IMAGE=x root=/dev/vda1' > "$T/cmdline"; : > "$T/welcome.fail"; run welcome
[ "$(shown)" = 1 ] && [ ! -e "$H/.local/state/omaxian/welcome.done" ] && ok "welcome: window did not appear -> tried again next login" || ko "welcome fail"
rm "$T/welcome.fail"; run welcome; run welcome
[ "$(shown)" = 2 ] && [ -e "$H/.local/state/omaxian/welcome.done" ] && ok "welcome: shown once on the installed system" || ko "welcome once ($(shown))"
grep -q 'session-extras menu' $P/etc/X11/Xsession.d/39omaxian-session-extras && grep -q 'session-extras welcome' $P/etc/X11/Xsession.d/39omaxian-session-extras \
	&& [ -x "$X" ] && ok "Xsession hook wired" || ko "Xsession hook"

# --- welcome content: every button command parses, every program is one Omaxian ships
python3 - $P/usr/share/omaxian/welcome/content.json <<'PY' && ok "welcome content: titles, texts and buttons" || ko "welcome content"
import json, shlex, sys
c = json.load(open(sys.argv[1]))
assert c["title"] and c["intro"] and c["sections"]
for s in c["sections"]:
    assert s["title"] and s["text"]
    for b in s["buttons"]:
        assert b["label"]
        assert shlex.split(b["command"])[0] in ("omarchy-launch-tui", "omarchy-launch-floating-terminal-with-presentation", "xdg-open"), b
PY

# --- plugins wrapper
R=$T/root; mkdir -p "$R/usr/share/omaxian/src" "$R/var/lib/apt/lists"
printf '#!/bin/sh\necho "script $*" >> %s/p.log\n' "$T" > "$R/usr/share/omaxian/src/omaxian-plugins.sh"; chmod +x "$R/usr/share/omaxian/src/omaxian-plugins.sh"
printf '#!/bin/sh\necho "sudo $*" >> %s/p.log\n' "$T" > "$T/bin/sudo"; chmod +x "$T/bin/sudo"
W() { OMAXIAN_PLUGINS_ROOT=$R PATH="$T/bin:/usr/bin:/bin" sh $P/usr/bin/omaxian-plugins "$@" >/dev/null; }
W
[ "$(head -1 "$T/p.log")" = "sudo apt-get update" ] && grep -q '^script' "$T/p.log" && ok "plugins: refreshes empty package lists, then runs the script" || ko "plugins update ($(cat "$T/p.log"))"
: > "$T/p.log"; : > "$R/var/lib/apt/lists/deb.example_dists_x_main_binary-amd64_Packages"; W
! grep -q sudo "$T/p.log" && grep -q '^script' "$T/p.log" && ok "plugins: lists present -> no update" || ko "plugins no update"
grep -q 'omaxian-plugins.sh; do cp -a' scripts/build-packages.sh && grep -q 'ln -sfn ../community-plugins "$d/vendor/src/community-plugins"' scripts/build-packages.sh \
	&& ok "build wiring: script and plugin ports in /usr/share/omaxian/src" || ko "build wiring"
grep -q 'whiptail' packages/omaxian-session/debian/control && ok "omaxian-session depends on whiptail" || ko "whiptail dependency"
echo "$pass passed, $fail failed"; [ $fail = 0 ]
