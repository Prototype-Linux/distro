# UEFI boot only

Prototype Linux boots through GRUB EFI only. There is no BIOS/MBR
support: no `grub-pc`, no syslinux, no isolinux. `auto/config` sets
`--bootloaders grub-efi` and `--win32-loader false`.
