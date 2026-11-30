# VoxType voice dictation (preinstalled)

Since 0.4.1 the unmodified upstream `.deb` is installed on the ISO (build stage
`voxtype`, `s_voxtype` in scripts/build-rootfs.sh), together with `omaxian-voxtype`.
Up to 0.4.0 it was an optional group of the full ISO, which no longer exists.
Systems installed from an older ISO add it with `omaxian-optional install
voice-voxtype` (sha256-pinned download, `/usr/share/omaxian/voxtype.pin`).

## Pin and verification (scripts/fetch-voxtype.sh)

- `config/build.conf` pins:
  - `VOXTYPE_VERSION=1.3.2`, `VOXTYPE_DEB_REV=1`;
  - `VOXTYPE_DEB_SHA256=84b7256f…a7c0b0f`, the same as the GitHub asset digest;
  - `VOXTYPE_SIGNING_FPR=9CCF7915B750CAE8B095ED1AA3FC9F33FD209279`.
- The public release key is committed as `config/upstream-keys/voxtype-release.asc`.
  It is "Voxtype Release Signing <pete+voxtype-ci@peteonrails.com>", ed25519, expiring
  2030, and is identical on keys.openpgp.org and keyserver.ubuntu.com.
  **Trust on first use:** upstream doesn't publish the fingerprint in its docs or README.
- At fetch time the script:
  1. checks the sha256 pin, deleting the file on a mismatch;
  2. checks `voxtype_1.3.2-1_amd64.deb.asc`, which must give `VALIDSIG` by the pinned
     fingerprint;
  3. checks that `SHA256SUMS.txt` is signed by the same key. That file doesn't list the
     `.deb`, so the script also compares the avx2 and baseline binaries *inside* the
     `.deb` with the signed sums.
- gpg runs in a throwaway `--homedir`. Files are cached in `build/dl/voxtype-1.3.2/`,
  with an optional offline seed in `payload/voxtype/`. Both are gitignored, so no binary
  is committed.
- `tests/test-voxtype.sh` covers good, wrong sha, bad `.deb` signature, tampered sums
  and wrong signer.

## Packaging on Devuan / sysvinit

- **`voxtype` (upstream, unmodified).**
  - Depends: libasound2, libc6, curl, libvulkan1 (all on the image).
  - Recommends are not installed (`--no-install-recommends`): wtype and wl-clipboard
    are Wayland-only; on X11 the output goes through xclip.
  - Its postinst only prints hints (input group, `systemctl --user`). It changes nothing.
  - The shipped `/usr/lib/systemd/user/voxtype.service` stays inert, since there's no
    systemd.
  - About 1 GB installed (all backends, CUDA included); the .deb is about 500 MB.
- **`omaxian-voxtype` (ours, arch all, on the ISO and in the Omaxian apt repo).**
  - Depends: `voxtype (>= 1.1.1), xclip, libnotify-bin, procps`.
  - It diverts the upstream `/usr/bin/voxtype` to `/usr/bin/voxtype.upstream`. Ours
    picks avx512, avx2 (only with fma) or baseline, refuses CPUs below x86-64-v2 with a
    message, and with `VOXTYPE_GPU=1` picks vulkan and its GGUF worker.
  - `omaxian-voxtype-toggle` works like this:
    - with no model yet, it opens a terminal on `voxtype setup model` (needs internet);
    - otherwise it starts `voxtype -q daemon --clipboard` per user on demand (setsid, no
      systemd);
    - then it runs `voxtype record toggle`.
  - `/etc/X11/Xsession.d/36omaxian-voxtype` seeds
    `~/.config/i3/config.d/60-voxtype.conf` once per user:
    `bindsym Mod4+Ctrl+v exec --no-startup-id /usr/bin/omaxian-voxtype-toggle`.
    Super+Ctrl+V was free. A deleted file is not re-created (marker
    `~/.local/state/omaxian/voxtype-i3-seeded`).
  - **The `input` group is never touched.** The upstream evdev hotkey stays disabled, as
    in the upstream default `/etc/voxtype/config.toml`, so no keylogger-capable group
    membership is needed. Typing at the cursor (ydotool, trixie-backports, root uinput
    daemon) or the evdev hotkey are opt-in steps for the user. See
    `/usr/share/doc/omaxian-voxtype/README.Omaxian`.

## Usage

1. Press Super+Ctrl+V. The first time, pick a model in the terminal (base.en is about
   142 MB, tiny.en about 75 MB). No model is on the ISO, so this needs internet.
2. Press Super+Ctrl+V again to start recording, and once more to stop. The text is put
   on the clipboard by xclip; paste it with Ctrl+V (Shift+Insert in terminals).

Manual alternative: run `voxtype daemon --clipboard &`, then `voxtype record start`
and `voxtype record stop`.

## Known limits

- The fingerprint is trust-on-first-use (see above).
- A speech model needs internet on first use.
- The daemon isn't stopped at logout. It's per user and exits with the X session's
  processes only if they are killed; otherwise `pkill -f 'voxtype-.* daemon'`.
- When VoxType is upgraded online, Omaxian's wrapper stays: the diversion keeps the new
  upstream wrapper as `voxtype.upstream`.
- The CPU needs x86-64-v2 (SSSE3, SSE4.1, SSE4.2, POPCNT and CX16). Upstream doesn't
  ship a build for older CPUs, and even its "baseline" binary dies with SIGILL on them,
  including the default QEMU `qemu64` model. On such CPUs the wrapper exits with code
  132 and a clear message instead. In a VM, use `-cpu host` or `-cpu max`.
