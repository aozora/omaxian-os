#!/usr/bin/env python3
"""Write the Calamares community-plugins page from community-plugins/*/manifest.json.

  gen-plugin-netinstall.py <plugins-dir> <netinstall-plugins.conf>

Every port is unselected. The visible name is manifest "name"; the pick is a
hidden omaxian-pick:plugin:<id> child, recorded by omaxianpicks and applied
by the omaxianplugins job. An empty or missing plugins dir still writes a
page so the installer sequence is stable.
"""
import json
import os
import sys


def yaml_str(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ") + '"'


def plugins(src):
    found = []
    if not src or not os.path.isdir(src):
        return found
    for name in sorted(os.listdir(src)):
        man = os.path.join(src, name, "manifest.json")
        if not os.path.isfile(man):
            continue
        with open(man, encoding="utf-8") as fh:
            meta = json.load(fh)
        pid = meta.get("id") or name
        title = meta.get("name") or pid
        desc = (meta.get("description") or title).replace("\n", " ")
        if len(desc) > 240:
            desc = desc[:237] + "..."
        found.append((pid, title, desc))
    return found


def main():
    if len(sys.argv) != 3:
        print("usage: gen-plugin-netinstall.py <plugins-dir> <outfile>", file=sys.stderr)
        sys.exit(2)
    src, out = sys.argv[1], sys.argv[2]
    rows = plugins(src)
    lines = [
        "---",
        "# GENERATED from community-plugins/*/manifest.json by scripts/gen-plugin-netinstall.py",
        "groupsUrl: local",
        "required: false",
        "label:",
        '    sidebar: "Community plugins"',
        '    sidebar[it]: "Plugin della comunità"',
        '    title: "Optional community plugins"',
        '    title[it]: "Plugin opzionali della comunità"',
        "groups:",
    ]
    if not rows:
        lines += [
            '    - name: "No community plugins in this build"',
            '      description: "The shell checkout had no community-plugins ports."',
            "      selected: false",
            "      critical: false",
            "      hidden: true",
            "      packages: []",
        ]
    else:
        lines += [
            '    - name: "Community plugins"',
            '      description: "Optional shell plugins. The live session loads only the default plugins; the ones you tick here are enabled on the installed system."',
            "      selected: false",
            "      critical: false",
            "      hidden: false",
            "      expanded: true",
            "      subgroups:",
        ]
        for pid, title, desc in rows:
            marker = "omaxian-pick:plugin:" + pid
            lines += [
                "        - name: " + yaml_str(title),
                "          description: " + yaml_str(desc),
                "          selected: false",
                "          critical: false",
                "          hidden: false",
                "          subgroups:",
                "            - name: " + yaml_str(marker),
                '              description: "recorded by the installer; not shown"',
                # always: it counts only if the visible parent is ticked
                "              selected: true",
                "              critical: false",
                "              hidden: true",
                "              packages:",
                "                - " + yaml_str(marker),
            ]
    os.makedirs(os.path.dirname(out) or ".", exist_ok=True)
    with open(out, "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")
    print("gen-plugin-netinstall: %d plugin(s) -> %s" % (len(rows), out))


if __name__ == "__main__":
    main()
