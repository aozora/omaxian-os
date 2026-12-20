# Release process: build, test, sign, publish

How a release (for example 0.4.2) goes from the repo to apt.omaxian.org and
download.omaxian.org. Follow it in order. Nothing here contains a key or a
credential; the files that hold them are named, never copied.

Rules that apply to every step:

- Upload (step 8) only after the person releasing says so. Everything before it
  is local.
- Never print the values in `r2.env`, and never write secret key material into
  the repo, a log or a doc.
- Never overwrite users' settings (see "Upgrades and home folders" in the README).
- Work in `~/projects/omaxian-os`. Use a scratch directory outside the repo for
  VM images and helper scripts.

## What you need

| Item | Where |
|---|---|
| R2 credentials (`R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`) | `~/.config/omaxian/r2.env` |
| aws CLI | `build/awscli-venv/bin` (put it on `PATH`) |
| Public keyring (committed) | `keys/public/omaxian-archive-keyring.pgp`, fingerprint in `keys/public/fingerprint` |
| Secret key (primary + signing subkey) | kept by the maintainer outside the repo (see `docs/signing-key.md`); import it only into a temporary GnuPG home |
| Signing subkey fingerprint | `5CD4C2DB72E18C42DB59FD87F899ACD0AF4C4E75` |
| Host tools | see README "Build" (mmdebstrap reprepro squashfs-tools xorriso grub-pc-bin grub-efi-amd64-bin mtools dpkg-dev debhelper rsync jq gnupg qemu-system-x86 ovmf), plus `python3` and KVM for tests |

## 1. Prepare the sources

1. Branch from `omaxian-os-build` (for example `omaxian-0.4.2`).
2. Bump versions: `config/build.conf` (shell pin: tag, commit, status
   `pinned`), `scripts/check-shell-pins.sh`, `tests/check-present`, package
   `debian/changelog` files (a changed package needs a new version, or the
   rootfs must be rebuilt from scratch and users' apt will not see it),
   `CHANGELOG.md`, README header.
3. Run the unit tests: `for t in tests/test-*.sh; do bash $t || echo FAIL $t; done`.
   `tests/test-omaxian-sources-upgrade.sh` already failed before 0.4.2; every
   other test must pass.
4. Check the pins: `bash scripts/check-shell-pins.sh <shell checkout> <vendor/prebuilt-versions>` runs inside the package build.

## 2. Build the packages

```sh
make keys packages          # builds the .debs into out/debs; keys only creates a TEST key if none exists
bash scripts/make-repo.sh   # reprepro repo in repo-local/
bash scripts/sign-repo-local.sh   # TEST signature, enough for building the image
```

- `make keys packages` does **not** make the repo; run `make-repo.sh` after it.
- If `repo-local/` already holds a package version with different content,
  move `repo-local/` away first, or reprepro refuses it.
- `build-packages.sh` runs the package-time checks (shell pins, image keyring,
  `update-home --manifest` for `current.manifest`).
- Do not run `make iso`: it chains `repo` and `keys` and would redo the steps
  above. Use the scripts in step 3.

## 3. Build the rootfs and the ISO (needs sudo)

Always from scratch when any package changed under the same version:

```sh
cd ~/projects/omaxian-os && set -o pipefail
sudo bash scripts/umount-chroot.sh build/rootfs
sudo rm -rf --one-file-system build/rootfs build/rootfs.stamps build/iso
sudo -E bash scripts/build-rootfs.sh 2>&1 | tee build/rootfs-<version>.log
sudo -E bash scripts/build-iso.sh    2>&1 | tee build/iso-<version>.log
```

The ISO lands in `out/omaxian-<version>-<codename>-amd64.iso` (root-owned).
`build-rootfs.sh` also writes `out/omaxian.packages` and, through
`tools/package-sources.sh`, `out/package-sources-<version>.md` and the same file
in `docs/` (commit that one). Each rootfs stage leaves a stamp in
`build/rootfs.stamps/`; re-running resumes there. Useful variables:
`BUILD_MIRROR`, `PREFETCH=1`, `DEB_SEED=<dir>`.

Check the result before testing:

```sh
ls build/rootfs/usr/libexec/omaxian/update-home build/rootfs/usr/share/omaxian/home-manifests/
bash scripts/lint-release.sh      # must end with LINT RESULT: PASS
```

## 4. Test the ISO

### 4a. Boot test (always)

```sh
ISO=out/omaxian-<version>-<codename>-amd64.iso
ACCEL=kvm bash scripts/boot-test.sh $ISO uefi 240 <version>u > build/boot-<version>-uefi.log 2>&1
ACCEL=kvm bash scripts/boot-test.sh $ISO bios 240 <version>b > build/boot-<version>-bios.log 2>&1
```

Arguments: ISO, firmware (`uefi` or `bios`), seconds, screenshot prefix.
Screenshots go to `shots/<prefix>-NNNNs.png`. Look at the last one of each:
the live desktop and the Calamares welcome page must show. "Not enough drive
space" is expected because the test VM has no disk. Delete the screenshots
afterwards; they are not committed.

### 4b. Install test (when the installer, partitioning or boot changed)

Create a qcow2 disk (about 30 GB), boot the ISO in QEMU with KVM and the OVMF
firmware, and install with "Erase disk": once unencrypted, once encrypted.
Reboot, log in, and check zram, groups, the shell version, Folio, and that
`update-home` log is empty or sensible. A QMP socket plus `tools/qmon.py`
gives screenshots and key input. Delete the disk afterwards.

### 4c. Upgrade test (when a package that existing users have changed)

1. Install the **previous published ISO** into a VM (unencrypted UEFI is
   enough) and let `omaxian-firstboot` finish (it holds the apt lock).
2. Customise settings: edit `~/.config/omarchy/shell.json` (for example the bar
   position) and the i3 config; copy the whole `~/.config` aside.
3. Serve `repo-local/` over HTTP from the host, point the VM's apt at it and
   run `sudo apt update && sudo apt full-upgrade`. No conffile prompt may
   appear.
4. Reboot and log in. Check: shell version is the new one; every file under
   `~/.config` is byte-identical to the copy; `~/.local/state/omaxian/home-update.log`
   lists no `.config` path; the customised bar position is still applied; the
   desktop works.
5. `update-home --dry-run` shows what would change without writing.
6. Delete the VM.

## 5. Sign the repository with the real key

The signing subkey must be only in a temporary keyring, in RAM:

```sh
export GNUPGHOME=$(mktemp -d /dev/shm/gnupg.XXXX); chmod 700 "$GNUPGHOME"
gpg --batch --import <path to the secret key file>      # prints nothing secret
bash scripts/sign-repo.sh        # signs repo-local/dists/excalibur, verifies, exports the public keyring
rm -rf "$GNUPGHOME"; unset GNUPGHOME
```

`sign-repo.sh` refuses the throwaway test key and checks the signature. It
does not upload anything. If `repo-local/` was signed with the test key
(step 2), signing again with the real key is required before any publish:
`publish-r2.sh` refuses a test-signed repo.

## 6. Stage the release directory

`out/<version>/` is what gets uploaded. It must contain:

```
omaxian-<version>-<codename>-amd64.iso
omaxian-<version>-<codename>-amd64.iso.sha256
SHA256SUMS
debs/  omaxian.packages  package-sources-<version>.md
```

```sh
cd ~/projects/omaxian-os/out
mv omaxian-<version>-<codename>-amd64.iso <version>/
cd <version>
sha256sum omaxian-<version>-<codename>-amd64.iso | tee SHA256SUMS > omaxian-<version>-<codename>-amd64.iso.sha256
cp -f ../debs/*.deb debs/ && cp -f ../omaxian.packages ../package-sources-<version>.md .
```

Remove any older ISO and checksum files from `out/<version>/` first, using
literal paths (the shell safety check blocks `rm` with a variable).

## 7. Dry runs

Both are safe: `DRY_RUN=1` is the default and uploads nothing. With
credentials the script also runs `scripts/lint-release.sh` first and
refuses a repo signed with the test key.

```sh
cd ~/projects/omaxian-os
set -a; . ~/.config/omaxian/r2.env; set +a
export R2_ENDPOINT="https://$R2_ACCOUNT_ID.r2.cloudflarestorage.com"
export PATH="$PWD/build/awscli-venv/bin:$PATH"

DRY_RUN=1 bash scripts/publish-r2.sh apt
OUTDIR=$PWD/out/<version> DRY_RUN=1 bash scripts/publish-r2.sh iso
```

Review the lists: the apt run should upload the new debs, `dists/excalibur/*`
and the keyring, and **no deletions** (the script never uses `--delete`). The
iso run should list the ISO, its `.sha256` and `SHA256SUMS` under
`releases/<version>/`. Without credentials the same command prints an offline
plan instead.

## 8. Publish (only after the maintainer says go)

```sh
DRY_RUN=0 bash scripts/publish-r2.sh apt      # pool first, then dists, then keyring
OUTDIR=$PWD/out/<version> DRY_RUN=0 bash scripts/publish-r2.sh iso
```

The order matters: apt first, so a user who installs the new ISO and runs
`apt update` finds matching packages.

## 9. Verify the public files

- `curl -sI https://apt.omaxian.org/dists/excalibur/InRelease` returns 200;
  download `InRelease` and the keyring and check them with `gpgv`
  (`gpg --verify` against `keys/public/omaxian-archive-keyring.pgp`), good
  signature from `5CD4C2DB…4E75`.
- A clean apt client lists the new `omaxian-session` version.
- `https://download.omaxian.org/releases/<version>/SHA256SUMS` matches the local
  file, and `sha256sum` of the downloaded ISO matches it (stream the hash, do
  not keep a second 3.5 GB copy).

## 10. After publishing

1. In `CHANGELOG.md`, replace "(unreleased)" with the release date. Mention the
   download location.
2. Add the released `omaxian-session` manifest to
   `packages/omaxian-session/files/usr/share/omaxian/home-manifests/`:
   ```sh
   dpkg-deb -x out/<version>/debs/omaxian-session_<ver>_all.deb "$SCRATCH/x"
   python3 -I packages/omaxian-session/files/usr/libexec/omaxian/update-home \
       --manifest "$SCRATCH/x/usr/share/omaxian/home-template" > packages/omaxian-session/files/usr/share/omaxian/home-manifests/<ver>.manifest
   ```
   Without it, the next upgrade cannot tell untouched files from edited ones
   for homes that were seeded by this release.
3. Commit the docs, merge the pull request, delete test VMs, screenshots and
   `build/test-*` directories.

## Script reference

| Script | Purpose |
|---|---|
| `scripts/fetch-*.sh` | download pinned sources (shell, Strata, fonts, voxtype, ydotool) |
| `scripts/build-packages.sh` | build the `omaxian-*` debs into `out/debs` with their checks |
| `scripts/make-repo.sh` | create the reprepro repo in `repo-local/` |
| `scripts/sign-repo-local.sh` | TEST signature for local image builds |
| `scripts/sign-repo.sh` | real signature with the archive subkey in `$GNUPGHOME`; exports the public keyring |
| `scripts/resign-repo.sh` | re-sign an existing repo |
| `scripts/build-rootfs.sh`, `build-iso.sh` | rootfs (mmdebstrap + stages) and ISO; need sudo |
| `scripts/umount-chroot.sh` | unmount a chroot before removing it |
| `scripts/check-*.sh` | pins, keyring, glibc, must-have paths, community deps |
| `scripts/lint-release.sh` | pre-publish lint, run by `publish-r2.sh` |
| `scripts/boot-test.sh` | QEMU boot test with screenshots |
| `scripts/publish-r2.sh apt\|iso` | upload to Cloudflare R2; `DRY_RUN=1` is the default |
| `tools/package-sources.sh` | per-release package source list |
