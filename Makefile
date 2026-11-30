# Omaxian OS image build. Root is needed for rootfs/iso (sudo is used).
#   make keys        # throwaway TEST signing key (real key: docs/signing-key.md)
#   make packages    # build omaxian-* debs into out/debs
#   make repo        # signed local reprepro repo in repo-local/
#   make iso         # rootfs + ISO: out/omaxian-<version>-*.iso (also: make)
#   make test        # QEMU (TCG) boot test, screenshots in shots/
#   make package-sources  # docs/package-sources-<version>.md from a packages file or rootfs
#   make publish-dry # show what publish-r2.sh would upload (no upload)
SHELL := /bin/bash
SUDO  ?= sudo -E
FW    ?= uefi
SECS  ?= 900

.PHONY: all keys fetch packages repo rootfs iso test package-sources lint-release publish-dry clean distclean
all: iso

keys:
	@test -e keys/public/omaxian-archive-keyring.pgp || bash scripts/gen-test-key.sh
fetch:
	bash scripts/fetch-omaxian.sh
	bash scripts/fetch-strata.sh build/pkg/.fetch-strata
	bash scripts/fetch-nerd-fonts.sh build/pkg/.fetch-nerd-fonts
	bash scripts/fetch-voxtype.sh
packages: fetch
	bash scripts/build-packages.sh
repo: keys packages
	bash scripts/make-repo.sh
rootfs: repo
	$(SUDO) bash scripts/build-rootfs.sh
iso: rootfs
	$(SUDO) bash scripts/build-iso.sh
test:
	bash scripts/boot-test.sh out/omaxian-*-amd64.iso $(FW) $(SECS) $(FW)
# From a built rootfs (preferred) or out/omaxian.packages + config/pins.
package-sources:
	bash tools/package-sources.sh
# Pre-publish lint (pool bytes, deletes, glibc, codename quoting, community deps, VM waits).
lint-release:
	bash scripts/lint-release.sh
publish-dry:
	DRY_RUN=1 bash scripts/publish-r2.sh apt
	DRY_RUN=1 bash scripts/publish-r2.sh iso
clean:
	-for d in build/rootfs build/rootfs-base build/rootfs-full; do [ ! -d "$$d" ] || $(SUDO) bash scripts/umount-chroot.sh "$$d"; done
	$(SUDO) rm -rf build/rootfs build/rootfs.* build/rootfs-* build/iso build/iso-* build/pkg
distclean: clean
	$(SUDO) rm -rf build out repo-local
