#!/bin/sh
# Verify shipped apt sources in the final squashfs: the only
# place that sees the end state (a chroot hook runs before
# live-build swaps chroot archives for binary ones).
# Live image: 4 Debian suites + installer pool in sources.list,
# Chrome as deb822 .sources, and ONLYOFFICE and FDM each as
# one plain archives definition (NAME.list + NAME.key, applied
# by live-build in both stages, signed by
# /etc/apt/trusted.gpg.d/NAME.key.gpg; trade-off: those keys
# are globally trusted, accepted for these two only after
# repeated Signed-By conflicts with split definitions and
# neither package creating its own runtime source).
# Installed system: preseed rewrites Debian as deb822 and drops
# the pool, leaving seven sources.
set -e
SQUASHFS="${1:-binary/live/filesystem.squashfs}"
test -f "$SQUASHFS"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
unsquashfs -quiet -dest "$WORK/root" "$SQUASHFS" \
    etc/apt etc/dpkg/dpkg.cfg.d etc/opt/chrome \
    etc/default/grub.d etc/xdg/autostart usr/local/bin >/dev/null
APT="$WORK/root/etc/apt"
fail() { echo "ERROR: $1" >&2; exit 1; }

for suite in trixie trixie-security trixie-updates trixie-backports; do
    grep -q "^deb .* ${suite} " "$APT/sources.list" \
        || fail "Debian suite ${suite} missing"
done
grep -q 'file:/run/live/medium' "$APT/sources.list" \
    || fail "installer pool source missing"
count="$(grep -c '^deb ' "$APT/sources.list")"
[ "$count" -eq 5 ] || fail "expected 5 one-line sources, found $count"

test -f "$APT/sources.list.d/google-chrome.sources" \
    || fail "google-chrome.sources missing"
test ! -e "$APT/sources.list.d/google-chrome.list" \
    || fail "duplicate google-chrome.list shipped"
test -f "$APT/sources.list.d/onlyoffice.list" \
    || fail "onlyoffice.list missing"
test ! -e "$APT/sources.list.d/onlyoffice-runtime.list" \
    || fail "duplicate onlyoffice-runtime.list shipped"
test ! -e "$APT/sources.list.d/onlyoffice.sources" \
    || fail "duplicate onlyoffice.sources shipped"
# ONLYOFFICE: exactly one source mentioning its repository,
# signed by its own keyring, which must ship present, non-empty
# and readable by everyone (apt drops privileges to _apt; a
# root-only keyring fails signature verification at runtime).
oo_files="$(grep -rl 'download.onlyoffice.com' \
    "$APT/sources.list.d/" || true)"
[ "$(printf '%s\n' "$oo_files" | grep -c .)" -eq 1 ] \
    || fail "expected exactly one ONLYOFFICE source, found: $oo_files"
[ "$oo_files" = "$APT/sources.list.d/onlyoffice.list" ] \
    || fail "ONLYOFFICE source is not onlyoffice.list: $oo_files"
test -s "$APT/trusted.gpg.d/onlyoffice.key.gpg" \
    || fail "onlyoffice keyring missing or empty"
[ -n "$(find "$APT/trusted.gpg.d/onlyoffice.key.gpg" -perm -o=r)" ] \
    || fail "onlyoffice keyring not world-readable"
grep -q "signed-by=/etc/apt/trusted.gpg.d/onlyoffice.key.gpg" \
    "$APT/sources.list.d/onlyoffice.list" \
    || fail "onlyoffice not signed by its own keyring"
# FDM: exactly one source mentioning its repository, the plain
# archives definition, signed by its own keyring present,
# non-empty and world-readable. Its package creates no source.
test -f "$APT/sources.list.d/freedownloadmanager.list" \
    || fail "freedownloadmanager.list missing"
fdm_files="$(grep -rl 'debrepo.freedownloadmanager.org' \
    "$APT/sources.list.d/" || true)"
[ "$(printf '%s\n' "$fdm_files" | grep -c .)" -eq 1 ] \
    || fail "expected exactly one FDM source, found: $fdm_files"
[ "$fdm_files" = "$APT/sources.list.d/freedownloadmanager.list" ] \
    || fail "FDM source is not freedownloadmanager.list: $fdm_files"
test -s "$APT/trusted.gpg.d/freedownloadmanager.key.gpg" \
    || fail "FDM keyring missing or empty"
[ -n "$(find "$APT/trusted.gpg.d/freedownloadmanager.key.gpg" -perm -o=r)" ] \
    || fail "FDM keyring not world-readable"
grep -q "signed-by=/etc/apt/trusted.gpg.d/freedownloadmanager.key.gpg" \
    "$APT/sources.list.d/freedownloadmanager.list" \
    || fail "FDM not signed by its own keyring"
# No third-party key may be globally trusted except the two
# documented keys above: nothing else in trusted.gpg.d may
# mention a third-party vendor.
if [ -d "$APT/trusted.gpg.d" ]; then
    third_party="$(find "$APT/trusted.gpg.d" -maxdepth 1 \
        \( \( -iname '*onlyoffice*' ! -iname 'onlyoffice.key.gpg' \) \
           -o \( -iname '*freedownloadmanager*' \
                 ! -iname 'freedownloadmanager.key.gpg' \) \
           -o -iname '*google*' -o -iname '*chrome*' \) -print)"
    [ -z "$third_party" ] \
        || fail "third-party key in trusted.gpg.d: $third_party"
fi
test -f "$APT/preferences.d/backports-kernel.pref" \
    || fail "backports kernel pin missing from image"
if grep -rq '^deb cdrom:' "$APT/"; then
    fail "cdrom apt source shipped"
fi
test ! -e "$WORK/root/etc/dpkg/dpkg.cfg.d/99-prototype-build-unsafe-io" \
    || fail "build accelerator shipped"
# FDM browser integration: the package ships the native host
# binary (/opt/freedownloadmanager/wenativehost) but no Chrome
# manifest; the app only writes a per-user one after first run,
# so a fresh live profile's extension cannot reach it and
# downloads fall back to Chrome. The system-wide manifest must
# ship, pointing at the binary, for our extension ID.
fdm_manifest="$WORK/root/etc/opt/chrome/native-messaging-hosts/org.freedownloadmanager.fdm5.cnh.json"
test -f "$fdm_manifest" || fail "FDM native messaging manifest missing"
grep -q '"/opt/freedownloadmanager/wenativehost"' "$fdm_manifest" \
    || fail "FDM manifest does not point at wenativehost"
grep -q 'ahmpjcflkgiildlgicmcieglgoilbfdp' "$fdm_manifest" \
    || fail "FDM manifest does not allow our extension"
# The extension only hands downloads to a running FDM; with the
# app closed Chrome downloads normally. FDM must autostart
# hidden in the tray in every KDE session (live and installed),
# exactly once: the system-wide entry, no skel duplicate.
fdm_autostart="$WORK/root/etc/xdg/autostart/freedownloadmanager.desktop"
test -f "$fdm_autostart" || fail "FDM autostart entry missing"
grep -qx 'Exec=/opt/freedownloadmanager/fdm --hidden' \
    "$fdm_autostart" \
    || fail "FDM autostart does not start fdm --hidden"
if grep -qx 'Hidden=true' "$fdm_autostart"; then
    fail "FDM autostart entry is disabled"
fi
# Panel launchers are written explicitly by first-login; filtering
# the schema default wrote an empty list and an icon-less panel.
first_login="$WORK/root/usr/local/bin/prototype-first-login.sh"
for launcher in google-chrome org.kde.dolphin \
    onlyoffice-desktopeditors; do
    grep -q "applications:${launcher}.desktop" "$first_login" \
        || fail "panel launcher ${launcher} missing from first-login"
done
# Dual boot: update-grub must run os-prober (GRUB >= 2.06 skips
# it unless explicitly enabled).
grep -q 'GRUB_DISABLE_OS_PROBER="false"' \
    "$WORK/root/etc/default/grub.d/10-prototype.cfg" \
    || fail "os-prober not enabled for dual boot"
echo "image sources ok: 5 one-line (Debian + pool) + Chrome deb822 + ONLYOFFICE list + FDM list"
