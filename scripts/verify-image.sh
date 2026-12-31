#!/bin/sh
# Verify shipped apt sources in the final squashfs: the only
# place that sees the end state (a chroot hook runs before
# live-build swaps chroot archives for binary ones).
# Live image: 4 Debian suites + installer pool in sources.list,
# Chrome as deb822 .sources, ONLYOFFICE as the runtime list
# shipped in includes.chroot (onlyoffice-runtime.list, signed
# by /etc/apt/keyrings/onlyoffice.gpg; the distinct name
# survives the archives swap, which deletes onlyoffice.list
# by name), and exactly one
# FDM source: the package's own, signed by
# /usr/share/keyrings/freedownloadmanager.gpg (its postinst
# creates it; declaring a second one conflicts on Signed-By).
# Installed system: preseed rewrites Debian as deb822 and drops
# the pool, leaving seven sources.
set -e
SQUASHFS="${1:-binary/live/filesystem.squashfs}"
test -f "$SQUASHFS"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
unsquashfs -quiet -dest "$WORK/root" "$SQUASHFS" \
    etc/apt etc/dpkg/dpkg.cfg.d usr/share/keyrings >/dev/null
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
test -f "$APT/sources.list.d/onlyoffice-runtime.list" \
    || fail "onlyoffice-runtime.list missing"
test ! -e "$APT/sources.list.d/onlyoffice.list" \
    || fail "build onlyoffice.list shipped"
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
[ "$oo_files" = "$APT/sources.list.d/onlyoffice-runtime.list" ] \
    || fail "ONLYOFFICE source is not onlyoffice-runtime.list: $oo_files"
test -s "$APT/keyrings/onlyoffice.gpg" \
    || fail "onlyoffice keyring missing or empty"
[ -n "$(find "$APT/keyrings/onlyoffice.gpg" -perm -o=r)" ] \
    || fail "onlyoffice keyring not world-readable"
grep -q "signed-by=/etc/apt/keyrings/onlyoffice.gpg" \
    "$APT/sources.list.d/onlyoffice-runtime.list" \
    || fail "onlyoffice not signed by its own keyring"
# FDM: exactly one source mentioning its repository, signed by
# the keyring its package installs; no second definition.
fdm_files="$(grep -rl 'debrepo.freedownloadmanager.org' \
    "$APT/sources.list.d/" || true)"
[ "$(printf '%s\n' "$fdm_files" | grep -c .)" -eq 1 ] \
    || fail "expected exactly one FDM source, found: $fdm_files"
grep -qi 'signed-by[:=] */usr/share/keyrings/freedownloadmanager.gpg' \
    "$fdm_files" || fail "FDM source not signed by its keyring"
test -f "$WORK/root/usr/share/keyrings/freedownloadmanager.gpg" \
    || fail "FDM keyring missing"
# Third-party keys must never be globally trusted: nothing in
# trusted.gpg.d may mention a third-party vendor, in any naming
# variant live-build or a package postinst might use.
if [ -d "$APT/trusted.gpg.d" ]; then
    third_party="$(find "$APT/trusted.gpg.d" -maxdepth 1 \
        \( -iname '*onlyoffice*' -o -iname '*freedownloadmanager*' \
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
echo "image sources ok: 5 one-line (Debian + pool) + Chrome deb822 + ONLYOFFICE list + FDM package source"
