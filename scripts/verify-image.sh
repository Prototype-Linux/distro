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
    etc/apt etc/dpkg/dpkg.cfg.d >/dev/null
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
echo "image sources ok: 5 one-line (Debian + pool) + Chrome deb822 + ONLYOFFICE list + FDM list"
