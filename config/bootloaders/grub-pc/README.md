# GRUB branding

live-build generates the GRUB config used by both grub-pc and
grub-efi from this directory (see binary_grub_cfg in live-build):
templates come from /usr/share/live/build/bootloaders/grub-pc and
files here override them. There is no config/bootloaders/grub-efi
input; putting a splash there does nothing.

- splash.png (800x600): theme.cfg enables live-theme/theme.txt
  only when /boot/grub/splash.png exists. Converted from the
  restored splash.svg on the #24242e background.
- live-theme/theme.txt: GRUB2 theme, title "Prototype Linux".
- grub.cfg: menu structure; @LINUX_LIVE@ and friends are replaced
  by live-build at build time.
