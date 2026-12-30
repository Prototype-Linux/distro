#!/bin/sh
# First-login desktop setup, in the documented order:
# 1. Apply the global theme WITH its desktop and window layout
#    (plasma-apply-lookandfeel --resetLayout, KDE Plasma docs).
# 2. Only then re-apply Prototype customizations the layout reset
#    would overwrite: Tela-nord icons, wallpaper, panel geometry.
# Runs once per user via the skel autostart entry, then removes it.
set -e

plasma-apply-lookandfeel --apply com.github.vinceliuice.Graphite-nord-dark --resetLayout || true

# Icons after the global theme, or the theme's icon choice wins.
if [ -x /usr/lib/plasma-changeicons ]; then
    /usr/lib/plasma-changeicons Tela-nord || true
else
    kwriteconfig6 --file kdeglobals --group Icons --key Theme Tela-nord || true
fi

# Wallpaper after the layout reset, which restores the theme default
# and restarts the shell. Autostart can fire before plasmashell is
# ready to accept it, so wait for the shell on D-Bus and retry,
# then also set it through the PlasmaShell scripting API, which
# writes the containment config directly.
WALLPAPER=/usr/share/wallpapers/PrototypeLinux/contents/images/1920x1080.png
for i in 1 2 3 4 5 6 7 8 9 10; do
    if qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript 'true' >/dev/null 2>&1; then
        break
    fi
    sleep 2
done
plasma-apply-wallpaperimage "$WALLPAPER" || true
qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "
for (const desktop of desktops()) {
    desktop.wallpaperPlugin = 'org.kde.image';
    desktop.currentConfigGroup = ['Wallpaper', 'org.kde.image', 'General'];
    desktop.writeConfig('Image', 'file://$WALLPAPER');
}" || true

# Panel: 40px, opaque, not floating. plasmashellrc is the documented
# store; the evaluateScript call applies it to the running shell.
kwriteconfig6 --file plasmashellrc --group PlasmaViews --group "Panel 1" --key thickness 40 || true
kwriteconfig6 --file plasmashellrc --group PlasmaViews --group "Panel 1" --key floating 0 || true
kwriteconfig6 --file plasmashellrc --group PlasmaViews --group "Panel 1" --key panelOpacity 1 || true
qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
for (const panel of panels()) {
    panel.height = 40;
    panel.floating = false;
    panel.opacity = "opaque";
    for (const widget of panel.widgets("org.kde.plasma.digitalclock")) {
        widget.currentConfigGroup = ["Appearance"];
        widget.writeConfig("showDate", false);
    }
}' || true

rm -f "$HOME/.config/autostart/prototype-first-login.desktop"
