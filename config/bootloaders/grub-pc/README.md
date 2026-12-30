# GRUB branding

live-build generates the GRUB config used by both grub-pc and
grub-efi from this directory (see binary_grub_cfg in live-build):
templates come from /usr/share/live/build/bootloaders/grub-pc and
files here override them. There is no config/bootloaders/grub-efi
input; putting a splash there does nothing.

- splash.svg: live-build substitutes its build placeholders
  (@ARCHITECTURE@, build date, @LINUX_VERSIONS@) and converts it
  to /boot/grub/splash.png; theme.cfg enables live-theme/theme.txt
  only when that PNG exists. Never flatten it to a fixed PNG.
- live-theme/theme.txt: GRUB2 theme, title "Prototype Linux".
- grub.cfg: menu structure; @LINUX_LIVE@ and friends are replaced
  by live-build at build time.
