#!/usr/bin/env python3
# Enable the community plugins recorded by omaxianpicks. The live image's
# home template has only the shell's default plugins; this job edits the
# target's home template (and the new user's home, once it has a shell.json)
# so the installed system loads the picked ones. An empty list enables none.
import os
import libcalamares


def pretty_name():
    return "Enabling the selected community plugins"


def run():
    gs = libcalamares.globalstorage
    root = gs.value("rootMountPoint")
    if not root:
        return ("No root mount point", "rootMountPoint is not set")
    path = os.path.join(root, "var/lib/omaxian/community-plugins.list")
    ids = []
    if os.path.isfile(path):
        with open(path, encoding="utf-8") as fh:
            ids = [line.strip() for line in fh if line.strip() and not line.startswith("#")]
    if not ids:
        libcalamares.utils.debug("omaxian plugins: none selected")
        return None
    cmd = ["/usr/libexec/omaxian/enable-community-plugins", "--also-template"]
    user = gs.value("username") if gs.contains("username") else None
    if user:
        cmd += ["--user", user]
    cmd += ids
    rc = libcalamares.utils.target_env_call(cmd)
    if rc != 0:
        return ("Could not enable community plugins", " ".join(cmd) + " exited %s" % rc)
    libcalamares.utils.debug("omaxian plugins: %s" % ids)
    return None
