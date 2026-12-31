#!/bin/sh
# First-login desktop setup, in the documented order:
# 0. Disable the Plasma splash screen before anything else KDE.
#    Applying a look-and-feel package rewrites ksplashrc from the
#    theme defaults (a package without its own splash inherits the
#    Breeze fallback), so this runs first and again right after
#    the theme. ksplashrc [KSplash] Engine=none, Theme=None is
#    what the Splash Screen KCM writes for "None".
# 1. Apply the global theme WITH its desktop and window layout
#    (plasma-apply-lookandfeel --resetLayout, KDE Plasma docs).
# 2. Only then re-apply Prototype customizations the layout reset
#    would overwrite: Tela-nord icons, wallpaper, panel geometry.
# Runs once per user via the skel autostart entry, then removes it.
set -e

disable_splash() {
    kwriteconfig6 --file ksplashrc --group KSplash --key Engine none || true
    kwriteconfig6 --file ksplashrc --group KSplash --key Theme None || true
}
disable_splash

# Kate is the only text editor and must stay visible: drop any
# per-user launcher override that could hide it with NoDisplay.
rm -f "$HOME/.local/share/applications/org.kde.kate.desktop"

plasma-apply-lookandfeel --apply com.github.vinceliuice.Graphite-nord-dark --resetLayout || true
disable_splash

# Lock screen: solid #313745, same as the SDDM login screen.
kwriteconfig6 --file kscreenlockerrc --group Greeter --key WallpaperPlugin org.kde.color || true
kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.color --group General --key Color 49,55,69 || true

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
# Default by build channel: final releases use Prototype Mountain;
# nightly/beta and alpha keep the PrototypeLinux image, which the
# channel hook has already swapped for the beta/alpha variant.
# Plymouth is separate and unchanged: normal on release, beta/alpha
# variant on those channels.
CHANNEL="$(cat /etc/prototype-channel 2>/dev/null || echo release)"
case "$CHANNEL" in
    nightly|alpha)
        WALLPAPER=/usr/share/wallpapers/PrototypeLinux/contents/images/1920x1080.png
        ;;
    *)
        WALLPAPER=/usr/share/wallpapers/PrototypeMountain/contents/images/1920x1080.png
        ;;
esac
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

# Desktop icons, exactly as configured in Desktop Folder Settings:
# Top to Bottom, Align left, Manual sorting, Folders first, medium
# icon size, Medium label width, 2 text lines, folder preview popups,
# inline rename. Folder View schema (plasma-desktop containments/
# desktop main.xml): arrangement 1 = Columns, alignment 0 = Left,
# sortMode 0 = Manual/unsorted (the 01-/02-/03-/04- prefixes in
# ~/Desktop keep Trash first, then Chrome, Discover, ONLYOFFICE),
# iconSize 2 = 48px, labelWidth 1 = Medium. reloadConfig() is
# required or the running containment keeps the old layout.
qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
for (const desktop of desktops()) {
    desktop.currentConfigGroup = ["General"];
    desktop.writeConfig("arrangement", 1);
    desktop.writeConfig("alignment", 0);
    desktop.writeConfig("locked", false);
    desktop.writeConfig("sortMode", 0);
    desktop.writeConfig("sortDesc", false);
    desktop.writeConfig("sortDirsFirst", true);
    desktop.writeConfig("toolTips", false);
    desktop.writeConfig("renameInline", true);
    desktop.writeConfig("popups", true);
    desktop.writeConfig("previews", true);
    desktop.writeConfig("iconSize", 2);
    desktop.writeConfig("labelWidth", 1);
    desktop.writeConfig("textLines", 2);
    desktop.reloadConfig();
}' || true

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
    for (const widget of panel.widgets("org.kde.plasma.kickoff")) {
        widget.currentConfigGroup = ["General"];
        widget.writeConfig("icon", "prototype-logo");
        widget.writeConfig("menuLabel", "");
        widget.writeConfig("appNameFormat", 2);
        widget.writeConfig("alphaSort", true);
        widget.writeConfig("compactMode", true);
        widget.writeConfig("switchCategoryOnHover", true);
        widget.writeConfig("paneSwap", false);
        widget.writeConfig("favoritesDisplay", 1);
        widget.writeConfig("applicationsDisplay", 1);
        widget.writeConfig("primaryActions", 0);
        widget.writeConfig("showActionButtonCaptions", true);
        widget.reloadConfig();
    }
    // Pinned launchers: the task manager schema default includes
    // System Settings and Discover; drop those two, keep the rest.
    for (const type of ["org.kde.plasma.icontasks", "org.kde.plasma.taskmanager"]) {
        for (const widget of panel.widgets(type)) {
            widget.currentConfigGroup = ["General"];
            let launchers = widget.readConfig("launchers", "");
            if (!Array.isArray(launchers)) {
                launchers = String(launchers).split(",");
            }
            launchers = launchers.filter(function (launcher) {
                return launcher.indexOf("systemsettings") === -1
                    && launcher.indexOf("org.kde.discover") === -1
                    && launcher.indexOf("plasma-discover") === -1;
            });
            widget.writeConfig("launchers", launchers.join(","));
            widget.reloadConfig();
        }
    }
    for (const widget of panel.widgets("org.kde.plasma.digitalclock")) {
        widget.currentConfigGroup = ["Appearance"];
        widget.writeConfig("showDate", false);
        widget.reloadConfig();
    }
}' || true

# Live-session welcome, shown once here and never on an installed
# system. live-boot is only activated by the boot=live kernel
# parameter (live-boot(7)), and it mounts the live medium at
# /run/live/medium; either signal means this is a live session.
# The dialog runs after the desktop setup above, so it does not
# block the desktop from loading.
if grep -qw 'boot=live' /proc/cmdline 2>/dev/null || [ -d /run/live/medium ]; then
    if command -v kdialog >/dev/null 2>&1; then
        # kdialog has no option to disable closing, so the message is
        # shown in one-second slices with a countdown for the first
        # ten seconds: closing it just brings it back until the
        # countdown ends, then it stays until the user dismisses it.
        welcome_text='Thank you for testing Prototype Linux!

Feel free to poke around, try everything out, and see what you think of the system. Nothing you do here will change your installed system.

Unfortunately, to install Prototype Linux for now, you will need to restart your computer and select the installer option in the boot menu.'
        remaining=10
        while [ "$remaining" -gt 0 ]; do
            timeout 1 kdialog --title 'Welcome to Prototype Linux' \
                --msgbox "$welcome_text

Please wait $remaining seconds..." >/dev/null 2>&1 || true
            remaining=$((remaining - 1))
        done
        kdialog --title 'Welcome to Prototype Linux' \
            --msgbox "$welcome_text" || true
    fi
fi

rm -f "$HOME/.config/autostart/prototype-first-login.desktop"
