# Prototype Linux build entry points.
#
# Channel selects the default wallpaper:
#   release -> PrototypeMountain    (stable releases; Plymouth normal)
#   nightly -> 1920x1080_beta.png   (CI nightly builds)
#   alpha   -> 1920x1080_alpha.png  (private manual builds)
#
# Usage:
#   make release   configure + build a release ISO
#   make nightly   configure + build a nightly ISO
#   make alpha     configure + build a private alpha ISO
#   make clean     remove build artifacts

# Single version switch: empty while Prototype Linux has no
# version scheme. When versioning starts, set this one value
# and wire it into os-release VERSION/VERSION_ID (About,
# fastfetch), the installer banner and GRUB menu titles.
# See docs/DEVELOPMENT.md, "No version number yet".
PROTOTYPE_VERSION :=

CHANNEL_FILE := config/includes.chroot/etc/prototype-channel

.PHONY: release nightly alpha build config clean check
.NOTPARALLEL:

release: CHANNEL := release
nightly: CHANNEL := nightly
alpha: CHANNEL := alpha

release nightly alpha: config build

config:
	@mkdir -p $(dir $(CHANNEL_FILE))
	@echo "$(CHANNEL)" > $(CHANNEL_FILE)
	@echo "Channel: $(CHANNEL)"
	lb config

build:
	lb build

check:
	shellcheck auto/config auto/build auto/clean
	shellcheck config/hooks/normal/*.hook.chroot config/includes.chroot/usr/local/bin/prototype-first-login.sh config/includes.chroot/lib/live/config/9999-prototype-live-password scripts/verify-image.sh

clean:
	lb clean --purge || true
	rm -f $(CHANNEL_FILE)
