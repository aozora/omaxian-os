#!/usr/bin/env python3
"""config/optional-groups.list -> Calamares netinstall.conf.

Same CLI as scripts/gen-netinstall.sh (which execs this), except
--optional-flatpaks stays in the shell wrapper.

Marker packages (omaxian-pick:flatpak:… and omaxian-pick:appimage:…) are
hidden children of the row whose name is the short app name. Calamares
shows the group/subgroup name and still puts the marker in
packageOperations when that row is selected. Rows whose 7th field is the
same parent name are emitted as subgroups of that parent (Telegram and
Discord under "Internet applications").
"""
import sys


def die(msg):
    print("gen-netinstall: " + msg, file=sys.stderr)
    sys.exit(1)


def parse_args(argv):
    if len(argv) < 3:
        die("usage: gen-netinstall.py <groups.list> <netinstall.conf> [more.list ...] [--appimages <manifest>]")
    lists = []
    manifest = ""
    i = 3
    while i < len(argv):
        if argv[i] == "--appimages":
            if i + 1 >= len(argv):
                die("--appimages needs a manifest path")
            manifest = argv[i + 1]
            i += 2
        else:
            lists.append(argv[i])
            i += 1
    return argv[1], argv[2], lists, manifest


def read_groups(paths):
    rows = []
    for path in paths:
        with open(path, encoding="utf-8") as fh:
            for raw in fh:
                line = raw.strip()
                if not line or line.startswith("#"):
                    continue
                parts = line.split("|")
                while len(parts) < 7:
                    parts.append("")
                gid, name, desc, sel, pkgs, fps, parent = parts[:7]
                if sel not in ("true", "false"):
                    die("%s: selected must be true or false (group %s)" % (path, gid))
                rows.append({
                    "id": gid,
                    "name": name,
                    "desc": desc,
                    "sel": sel,
                    "pkgs": pkgs.split(),
                    "fps": fps.split(),
                    "parent": parent.strip(),
                })
    return rows


def markers_for(row):
    # "tool:<id>" entries go to omaxian-tool; everything else is a Flatpak
    return ["omaxian-pick:" + (f if f.startswith("tool:") else "flatpak:" + f) for f in row["fps"]]


def yaml_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def emit_packages(lines, indent, packages):
    if not packages:
        return
    pad = " " * indent
    lines.append(pad + "packages:")
    for pkg in packages:
        if pkg.startswith("omaxian-pick:"):
            lines.append(pad + "  - " + yaml_str(pkg))
        else:
            lines.append(pad + "  - " + pkg)


def emit_hidden_markers(lines, indent, markers):
    # A hidden entry keeps its own checked state (Calamares does not tick it
    # with its parent) and counts only if the visible parent is ticked: it must
    # always be selected, or ticking the parent records nothing.
    if not markers:
        return
    pad = " " * indent
    lines.append(pad + "subgroups:")
    for marker in markers:
        sub = " " * (indent + 2)
        lines.append(sub + "- name: " + yaml_str(marker))
        lines.append(sub + "  description: " + yaml_str("recorded by the installer; not shown"))
        lines.append(sub + "  selected: true")
        lines.append(sub + "  critical: false")
        lines.append(sub + "  hidden: true")
        emit_packages(lines, indent + 4, [marker])


def emit_visible(lines, indent, name, desc, selected, apt, markers, extra_keys=()):
    pad = " " * indent
    lines.append(pad + "- name: " + yaml_str(name))
    lines.append(pad + "  description: " + yaml_str(desc))
    lines.append(pad + "  selected: " + selected)
    lines.append(pad + "  critical: false")
    lines.append(pad + "  hidden: false")
    for key, val in extra_keys:
        lines.append(pad + "  " + key + ": " + val)
    emit_packages(lines, indent + 2, apt)
    emit_hidden_markers(lines, indent + 2, markers)


def emit_row(lines, indent, row):
    emit_visible(lines, indent, row["name"], row["desc"], row["sel"], row["pkgs"], markers_for(row))


def parent_description(name, children):
    if name == "Internet applications":
        return "Telegram and Discord"
    return ", ".join(c["name"] for c in children)


def emit_groups(rows):
    lines = []
    seen_parents = set()
    for row in rows:
        parent = row["parent"]
        if parent:
            if parent in seen_parents:
                continue
            seen_parents.add(parent)
            children = [r for r in rows if r["parent"] == parent]
            selected = "true" if any(c["sel"] == "true" for c in children) else "false"
            emit_visible(
                lines, 4, parent, parent_description(parent, children), selected, [], [],
                extra_keys=(("expanded", "true"),),
            )
            # The visible parent has no packages of its own. Replace the empty
            # hidden-marker block emit_visible would skip with the children.
            # emit_visible with no apt and no markers does not open subgroups,
            # so open it here.
            lines.append("      subgroups:")
            for child in children:
                emit_visible(lines, 8, child["name"], child["desc"], child["sel"], child["pkgs"], markers_for(child))
        else:
            emit_row(lines, 4, row)
    return lines


def read_manifest(path, kind):
    rows = []
    with open(path, encoding="utf-8") as fh:
        for raw in fh:
            line = raw.rstrip("\n")
            if not line or line.startswith("#"):
                continue
            parts = line.split("\t")
            while len(parts) < 7:
                parts.append("")
            gid, _glob, _method, _source, klass, _sha, label = parts[:7]
            if klass != kind:
                continue
            if not gid.replace(".", "").replace("_", "").replace("-", "").isalnum():
                die("bad AppImage id %r" % gid)
            lname, _, ldesc = label.partition(": ")
            if not label:
                lname, ldesc = gid, gid + " (AppImage)"
            ldesc = ldesc[:1].upper() + ldesc[1:] if ldesc else ldesc
            rows.append((lname, ldesc, gid))
    return rows


def emit_appimages(lines, manifest):
    picks = read_manifest(manifest, "pick")
    extras = read_manifest(manifest, "optional")
    if not picks:
        die("no pick AppImages in " + manifest)
    if not extras:
        die("no optional AppImages in " + manifest)
    emit_visible(
        lines, 4, "Apps (AppImages)",
        "AppImages copied into ~/AppImages (downloaded after install, once online)",
        "true", [], [], extra_keys=(("expanded", "true"),),
    )
    lines.append("      subgroups:")
    for name, desc, gid in picks:
        emit_visible(
            lines, 8, name, desc + " (AppImage)", "true", [],
            ["omaxian-pick:appimage:" + gid],
        )
    emit_visible(
        lines, 4, "Extra apps (downloaded after install)",
        "AppImages not on the ISO: downloaded into ~/AppImages after installation, once the machine is online",
        "false", [], [], extra_keys=(("expanded", "true"),),
    )
    lines.append("      subgroups:")
    for name, desc, gid in extras:
        emit_visible(
            lines, 8, name, desc + " (AppImage, downloaded after install)", "false", [],
            ["omaxian-pick:appimage:" + gid],
        )


HEADER = """---
# GENERATED from config/optional-groups.list by scripts/gen-netinstall.sh
groupsUrl: local
required: false
label:
    sidebar: "Applications"
    sidebar[it]: "Applicazioni"
    title: "Optional applications (installed from the network)"
    title[it]: "Applicazioni opzionali (installate dalla rete o dal pacchetto offline)"
groups:
"""


def main(argv):
    first, out, more, manifest = parse_args(argv)
    rows = read_groups([first] + more)
    lines = emit_groups(rows)
    if manifest:
        emit_appimages(lines, manifest)
    text = HEADER + "\n".join(lines) + "\n"
    with open(out, "w", encoding="utf-8") as fh:
        fh.write(text)


if __name__ == "__main__":
    main(sys.argv)
