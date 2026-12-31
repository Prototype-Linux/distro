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
    etc/default/grub.d etc/xdg/autostart etc/xdg/mimeapps.list \
    opt/google/chrome/initial_preferences opt/google/chrome/bookmarks.html \
    etc/os-release etc/issue etc/motd usr/local/bin \
    usr/share/applications usr/local/share/applications \
    etc/skel/.config/kglobalshortcutsrc \
    usr/share/plasma/desktoptheme/Graphite-nord-dark/widgets/panel-background.svg \
    usr/share/plasma/desktoptheme/Graphite-nord-dark/solid/widgets/panel-background.svg \
    >/dev/null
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
# The desktop IDs are the real ones from the shipped packages
# (google-chrome-stable, dolphin, plasma-discover,
# onlyoffice-desktopeditors), so
# each file must exist in the image, not just be named in the
# script. The launchers value must stay a JS array: joining it
# into one comma string stored a single escaped entry and the
# panel showed one broken Chrome shortcut only.
first_login="$WORK/root/usr/local/bin/prototype-first-login.sh"
for launcher in google-chrome org.kde.dolphin \
    org.kde.discover onlyoffice-desktopeditors; do
    grep -q "applications:${launcher}.desktop" "$first_login" \
        || fail "panel launcher ${launcher} missing from first-login"
    test -f "$WORK/root/usr/share/applications/${launcher}.desktop" \
        || fail "panel launcher ${launcher}.desktop not in image"
done
if grep -q 'join(",")' "$first_login"; then
    fail "panel launchers joined into one string, must stay an array"
fi
# Launcher order is Chrome, Dolphin, Discover, ONLYOFFICE.
order="$(grep -o 'applications:[a-z.-]*\.desktop' "$first_login" \
    | head -n 4 | tr '\n' ' ')"
[ "$order" = "applications:google-chrome.desktop applications:org.kde.dolphin.desktop applications:org.kde.discover.desktop applications:onlyoffice-desktopeditors.desktop " ] \
    || fail "panel launcher order wrong: $order"
# Desktop Folder settings from the reference screenshot and the
# Graphite-dark (not -round) window decoration, re-applied by
# first-login after the look-and-feel reset.
for setting in 'writeConfig("arrangement", 1)' \
    'writeConfig("alignment", 0)' 'writeConfig("sortMode", 0)' \
    'writeConfig("sortDirsFirst", true)' \
    'writeConfig("toolTips", false)' \
    'writeConfig("renameInline", true)' \
    'writeConfig("popups", true)' 'writeConfig("iconSize", 2)' \
    'writeConfig("labelWidth", 0)' 'writeConfig("textLines", 2)' \
    '__aurorae__svg__Graphite-dark' 'panel.opacity = "opaque"'; do
    grep -qF "$setting" "$first_login" \
        || fail "first-login setting missing: $setting"
done
if grep -q '__aurorae__svg__Graphite-dark-round' "$first_login"; then
    fail "window decoration must be Graphite-dark, not -round"
fi
# Opaque panel: theme root panel background must be the solid
# artwork, and the broken GNOME GTK theme app the Graphite GTK
# install drops must not ship. Emoji Selector (part of
# plasma-desktop, cannot be uninstalled alone) is hidden by a
# higher-precedence Hidden override and its shortcut disabled
# in the skel.
cmp -s "$WORK/root/usr/share/plasma/desktoptheme/Graphite-nord-dark/widgets/panel-background.svg" \
    "$WORK/root/usr/share/plasma/desktoptheme/Graphite-nord-dark/solid/widgets/panel-background.svg" \
    || fail "panel background is not the opaque solid artwork"
test ! -e "$WORK/root/usr/share/applications/org.gnome.GTK4ThemeSwitcher.desktop" \
    || fail "GNOME-GTK-Theme-Setting shipped"
grep -qx 'Hidden=true' \
    "$WORK/root/usr/local/share/applications/org.kde.plasma.emojier.desktop" \
    || fail "Emoji Selector not hidden"
grep -qx '_launch=none' \
    "$WORK/root/etc/skel/.config/kglobalshortcutsrc" \
    || fail "Emoji Selector shortcut not disabled"
# Default applications: .deb always opens in Discover (PeaZip
# also claims the type as an archive, which made FDM show an
# app chooser), and Chrome is the default browser. The system
# mimeapps.list must ship with both defaults and the PeaZip
# association removed, and the desktop files must exist.
mimeapps="$WORK/root/etc/xdg/mimeapps.list"
test -f "$mimeapps" || fail "system mimeapps.list missing"
for deb_type in application/vnd.debian.binary-package \
    application/x-deb; do
    grep -qx "${deb_type}=org.kde.discover.desktop;" "$mimeapps" \
        || fail "Discover not default for ${deb_type}"
done
grep -q 'peazip.desktop' "$mimeapps" \
    || fail "PeaZip .deb association not removed in mimeapps.list"
for web_type in x-scheme-handler/http x-scheme-handler/https \
    text/html; do
    grep -qx "${web_type}=google-chrome.desktop;" "$mimeapps" \
        || fail "Chrome not default for ${web_type}"
done
test -f "$WORK/root/usr/share/applications/org.kde.discover.desktop" \
    || fail "org.kde.discover.desktop not in image"
# Chrome first run: no terms, analytics or default-browser
# prompts, but the sign-in prompt stays. This is done with
# initial_preferences only, never a managed policy, so the
# browser does not show as managed. Sign-in must stay allowed:
# fail if anything suppresses it.
chrome_prefs="$WORK/root/opt/google/chrome/initial_preferences"
test -f "$chrome_prefs" || fail "Chrome initial_preferences missing"
for pref in '"check_default_browser": false' \
    '"make_chrome_default_for_user": true' \
    '"suppress_first_run_default_browser_prompt": true' \
    '"require_eula": false' \
    '"reporting_enabled": true'; do
    grep -qF "$pref" "$chrome_prefs" \
        || fail "Chrome initial preference missing: $pref"
done
if grep -qE 'skip_first_run_ui|BrowserSignin|SyncDisabled' \
    "$chrome_prefs"; then
    fail "Chrome sign-in prompt must stay, do not suppress it"
fi
test ! -e "$WORK/root/etc/opt/chrome/policies" \
    || fail "Chrome managed policies shipped, browser would show managed"
# Dual boot: update-grub must run os-prober (GRUB >= 2.06 skips
# it unless explicitly enabled).
grep -q 'GRUB_DISABLE_OS_PROBER="false"' \
    "$WORK/root/etc/default/grub.d/10-prototype.cfg" \
    || fail "os-prober not enabled for dual boot"
# Identity: no version scheme yet, so os-release must carry
# no VERSION/VERSION_ID/VERSION_CODENAME (About showed the
# Debian base "13"), the logo stays, and the only project
# link is the .org one, in os-release and the Chrome
# bookmark; the old .com site name must not ship.
os_release="$WORK/root/etc/os-release"
test -f "$os_release" || fail "os-release missing"
if grep -qE '^(VERSION|VERSION_ID|VERSION_CODENAME)=' "$os_release"; then
    fail "os-release carries a version, Prototype has none yet"
fi
grep -qx 'LOGO=prototype-logo' "$os_release" \
    || fail "os-release LOGO missing"
grep -qx 'HOME_URL="https://prototypelinux.pixelfucker.org/"' \
    "$os_release" || fail "os-release HOME_URL is not the .org link"
if grep -rq 'prototypelinux.lucmsilva.com' "$os_release" \
    "$WORK/root/opt/google/chrome/bookmarks.html"; then
    fail "old .com Prototype link shipped, only .org stays"
fi
grep -q 'https://prototypelinux.pixelfucker.org/' \
    "$WORK/root/opt/google/chrome/bookmarks.html" \
    || fail "Chrome bookmark is not the .org link"
# Visible branding: Prototype in the obvious places, Debian
# only technical (suites, mirrors, ID_LIKE, installer internals).
grep -qx 'PRETTY_NAME="Prototype Linux"' "$os_release" \
    || fail "os-release PRETTY_NAME is not Prototype Linux"
grep -qx 'NAME="Prototype Linux"' "$os_release" \
    || fail "os-release NAME is not Prototype Linux"
grep -q 'Prototype Linux' "$WORK/root/etc/issue" \
    || fail "etc/issue is not Prototype branded"
grep -q 'Prototype Linux' "$WORK/root/etc/motd" \
    || fail "etc/motd is not Prototype branded"
grep -q 'GRUB_DISTRIBUTOR="Prototype Linux"' \
    "$WORK/root/etc/default/grub.d/10-prototype.cfg" \
    || fail "GRUB distributor is not Prototype Linux"
if grep -qiE 'debian|trixie' "$WORK/root/etc/issue" \
    "$WORK/root/etc/motd" \
    "$WORK/root/etc/default/grub.d/10-prototype.cfg"; then
    fail "visible Debian branding shipped in identity files"
fi
if grep -iE 'debian|trixie' "$os_release" \
    | grep -qv '^#\|^ID_LIKE=debian$'; then
    fail "visible Debian branding shipped in os-release"
fi
echo "image ok: sources, defaults, identity without version, .org link only"
