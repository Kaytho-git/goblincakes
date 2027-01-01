# GOBLINCAKES: runs at every login, before KWin and Plasma start.
# (Sourced by startplasma, so: no "exit", and unset our variables at the end.)

# On an atomic system every file in /usr has the same date, so Plasma never
# notices that our theme changed and keeps showing old cached images
# (e.g. a top bar and dock without background, an old wallpaper). When the GOBLINCAKES
# theme or wallpaper files differ from last login, throw those caches away.
_gc_state="${XDG_STATE_HOME:-$HOME/.local/state}/goblincakes"
_gc_cache="${XDG_CACHE_HOME:-$HOME/.cache}"
_gc_sum=$(find /usr/share/plasma/desktoptheme/goblincakes \
               /usr/share/plasma/desktoptheme/goblincakes-levande \
               /usr/share/plasma/look-and-feel/org.goblincakes.desktop \
               /usr/share/aurorae/themes/goblincakes \
               /usr/share/wallpapers/goblincakes \
               /usr/share/plasma/plasmoids/org.goblincakes.* \
               -type f -exec cat {} + 2>/dev/null | cksum)
if [ "$_gc_sum" != "$(cat "$_gc_state/theme-sum" 2>/dev/null)" ]; then
    rm -rf "$_gc_cache"/plasma_theme_* "$_gc_cache"/plasma-svgelements* \
           "$_gc_cache"/ksvg-elements* "$_gc_cache"/icon-cache.kcache \
           "$_gc_cache"/plasmashell/qmlcache "$_gc_cache"/plasma_wallpaper* \
           "$_gc_cache"/plasma_engine_preview* "$_gc_cache"/thumbnails 2>/dev/null
    mkdir -p "$_gc_state"
    printf '%s\n' "$_gc_sum" > "$_gc_state/theme-sum"
fi

# Stil (Config → Utseende): Levande = the Plasma theme goblincakes-levande (the top bar as glass), Platt =
# goblincakes. Kept in step at every login (a new layout or `goblin dock reset` puts goblincakes back) – only
# when one of the two is in use, so a theme the user chose themselves is left alone.
_gc_look=$(cat "${XDG_CONFIG_HOME:-$HOME/.config}/goblincakes/utseende" 2>/dev/null)
_gc_theme=$(kreadconfig6 --file plasmarc --group Theme --key name 2>/dev/null)
case "${_gc_theme:-goblincakes}" in
    goblincakes|goblincakes-levande)
        _gc_want=goblincakes
        [ "$_gc_look" = levande ] && [ -e /usr/share/plasma/desktoptheme/goblincakes-levande/metadata.json ] \
            && _gc_want=goblincakes-levande
        [ "${_gc_theme:-goblincakes}" != "$_gc_want" ] && kwriteconfig6 --file plasmarc --group Theme --key name "$_gc_want"
        ;;
esac

# See-through windows while dragging OFF (12 Dec, /etc/xdg/kwinrc: KDE bug 505775 – shimmering window edges on
# Nvidia/Wayland, and it clashes with v2's glass). From 6 Oct this file wrote translucencyEnabled=true into every
# user's own kwinrc, so it is switched off there once; turning it on again in System Settings sticks.
_gc_flag="$_gc_state/translucency-off"
if [ ! -e "$_gc_flag" ]; then
    kwriteconfig6 --file kwinrc --group Plugins --key translucencyEnabled false
    mkdir -p "$_gc_state" && touch "$_gc_flag"
fi

# Window frames drawn by Aurorae v2 (10 Nov, Plasma 6.8): an own kwinrc that still names the old
# QML Aurorae for our frames is moved over (once). The /etc/xdg default is v2 already.
_gc_flag="$_gc_state/aurorae-v2"
if [ ! -e "$_gc_flag" ]; then
    case "$(kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key theme)" in
        ""|__aurorae__svg__goblincakes|__aurorae__svg__goblincakes-dk)
            if [ "$(kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key library)" = org.kde.kwin.aurorae ]; then
                kwriteconfig6 --file kwinrc --group org.kde.kdecoration2 --key library org.kde.kwin.aurorae.v2
            fi ;;
    esac
    mkdir -p "$_gc_state" && touch "$_gc_flag"
fi

# Meta+A belongs to Goblin AI: take it away from Plasma's "walk through activities"
# (once; changing it back in System Settings sticks). Done here, before KWin starts
# kglobalacceld, so it isn't overwritten.
_gc_flag="$_gc_state/meta-a-freed"
if [ ! -e "$_gc_flag" ]; then
    kwriteconfig6 --file kglobalshortcutsrc --group plasmashell --key "next activity" "none,Meta+A,Walk through activities"
    mkdir -p "$_gc_state" && touch "$_gc_flag"
fi

# Meta+Left/Right/Up rotate the screens (goblincakes-rotate.desktop, the user's choice 29 Oct):
# take them away from KWin's quick tile left/right/top (once; changing it back sticks)
_gc_flag="$_gc_state/meta-arrows-rotate"
if [ ! -e "$_gc_flag" ]; then
    for _gc_now in "Left:Window Quick Tile Left:Fönster snabbt sida vid sida till vänster" \
                   "Right:Window Quick Tile Right:Fönster snabbt sida vid sida till höger" \
                   "Up:Window Quick Tile Top:Fönster snabbt sida vid sida längst upp"; do
        kwriteconfig6 --file kglobalshortcutsrc --group kwin --key "$(echo "$_gc_now" | cut -d: -f2)" \
            "none,Meta+$(echo "$_gc_now" | cut -d: -f1),$(echo "$_gc_now" | cut -d: -f3)"
    done
    mkdir -p "$_gc_state" && touch "$_gc_flag"
fi

# Middle-click autoscroll as on Windows (11 Oct, the user's choice) in the Chromium-based
# Flatpaks – Chromium has it switched off on Linux. Firefox gets it from
# /usr/share/goblincakes/firefox. Once per browser, when it is installed; a browser
# installed later gets it at the next login. As a feature (--enable-features): the first
# version used --enable-blink-features, which Chromium shows a warning bar about in every
# window ("unsupported command line flag") – that line is swapped once (autoscroll2-).
# Not when the flags file already enables other features (a second --enable-features
# would replace them).
for _gc_was in org.chromium.Chromium:chromium com.google.Chrome:chrome com.brave.Browser:brave; do
    _gc_now="${_gc_was#*:}-flags.conf"
    _gc_was="${_gc_was%%:*}"
    _gc_flag="$_gc_state/autoscroll2-$_gc_was"
    [ -e "$_gc_flag" ] && continue
    [ -d "/var/lib/flatpak/app/$_gc_was" ] || [ -d "$HOME/.local/share/flatpak/app/$_gc_was" ] || continue
    _gc_now="$HOME/.var/app/$_gc_was/config/$_gc_now"
    [ -f "$_gc_now" ] && sed -i '/^--enable-blink-features=MiddleClickAutoscroll$/d' "$_gc_now"
    if ! grep -q 'enable-features' "$_gc_now" 2>/dev/null; then
        mkdir -p "$(dirname "$_gc_now")"
        [ -s "$_gc_now" ] && [ -n "$(tail -c1 "$_gc_now")" ] && echo >> "$_gc_now"
        echo '--enable-features=MiddleClickAutoscroll' >> "$_gc_now"
    fi
    mkdir -p "$_gc_state" && touch "$_gc_flag"
done

# Discord from Flathub → Discord's own build (11 Oct), once, in the background: login and
# settings come along (goblincakes-discord-move). The Flatpak mustn't start at this login
# while it moves; if the move fails it gets its autostart back and it's tried again next time.
_gc_flag="$_gc_state/discord-native"
if [ ! -e "$_gc_flag" ]; then
    if [ -d "$HOME/.local/share/flatpak/app/com.discordapp.Discord" ] && [ ! -x "$HOME/.local/share/discord-app/discord" ]; then
        _gc_auto="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/com.discordapp.Discord.desktop"
        _gc_was=0
        [ -e "$_gc_auto" ] && _gc_was=1 && rm -f "$_gc_auto"
        setsid /usr/libexec/goblincakes-discord-move "$_gc_flag" "$_gc_was" >/dev/null 2>&1 </dev/null &
    else
        mkdir -p "$_gc_state" && touch "$_gc_flag"
    fi
fi
# A dock icon pinned for the Flatpak points at Discord's own build once that's there
_gc_applets="${XDG_CONFIG_HOME:-$HOME/.config}/plasma-org.kde.plasma.desktop-appletsrc"
if [ -x "$HOME/.local/share/discord-app/discord" ] && [ -f "$_gc_applets" ] \
    && grep -q 'com\.discordapp\.Discord\.desktop' "$_gc_applets"; then
    sed -i '/^launchers=/s/com\.discordapp\.Discord\.desktop/discord.desktop/g' "$_gc_applets"
fi

# Discord through XWayland on Nvidia (12 Oct, the user: other people's streams stuttered – as
# if frames were skipped; at once smooth with --ozone-platform=x11). Electron picks Wayland by
# itself, and Discord's own chromiumSwitches setting only lets a few switches through, so the
# flag goes where Discord starts: our start script in Discord's place (every start through the menu,
# ~/.local/bin and our autostart) and Discord's own autostart file, which points straight at
# app-<version>/Discord and is rewritten by Discord. The script is checked at each login, on every
# card: anything but our script there (Discord's program, or one broken by the old way of adding
# the lines, 26 Nov) is put right.
_gc_launcher="$HOME/.local/share/discord-app/discord"
if [ -f "$_gc_launcher" ] \
    && { [ "$(head -c 2 "$_gc_launcher" 2>/dev/null)" != '#!' ] || ! grep -q 'GOBLINCAKES' "$_gc_launcher"; }; then
    /usr/libexec/goblincakes-config-install discord-launcher >/dev/null 2>&1 || :
fi
_gc_auto="${XDG_CONFIG_HOME:-$HOME/.config}/autostart/discord.desktop"
if [ -e /proc/driver/nvidia/version ] && [ -f "$_gc_auto" ] && ! grep -q 'ozone-platform' "$_gc_auto"; then
    sed -i '/^Exec=.*\/app-[0-9.]*\/Discord/s/$/ --ozone-platform=x11/' "$_gc_auto"
fi
# Discord's own file names the version folder, which is gone after the next Discord update
# (28 Oct, the user: Discord didn't start at login, app-1.0.166 → 1.0.167) – the launcher
# finds the newest version itself, so the entry points there instead
if [ -x "$_gc_launcher" ] && [ -f "$_gc_auto" ] && grep -q '^Exec=.*/app-[0-9.]*/Discord' "$_gc_auto"; then
    sed -i "/^Exec=/s|^Exec=[^ ]*/app-[0-9.]*/Discord|Exec=$_gc_launcher|; /^Icon=.*\\/app-[0-9.]*\\//s|^Icon=.*|Icon=${_gc_launcher%/*}/discord.png|" "$_gc_auto"
fi

# Autostart entries an AppImage wrote itself point into its temporary mount (/tmp/.mount_…),
# which is gone at the next login – WowUp's "start with the system" did that (15 Oct). They never
# work, so they go; GOBLINCAKES Config's own entries (Starta vid inloggning) start the AppImage.
# Those made before 15 Oct lack the app's quiet flag (WowUp --hidden, Archon --run-on-startup).
for _gc_f in "${XDG_CONFIG_HOME:-$HOME/.config}"/autostart/*.desktop; do
    [ -f "$_gc_f" ] || continue
    grep -q '^Exec=["]*/tmp/\.mount_' "$_gc_f" && rm -f "$_gc_f" && continue
    case "$_gc_f" in
        */appimage-wowup.desktop) _gc_arg=--hidden ;;
        */appimage-archon.desktop) _gc_arg=--run-on-startup ;;
        *) continue ;;
    esac
    grep -q '^X-GOBLINCAKES-Autostart=true' "$_gc_f" && ! grep -q -- "$_gc_arg" "$_gc_f" \
        && sed -i "s|^Exec=.*|& $_gc_arg|" "$_gc_f"
    # WowUp 2.24.1 shows its window despite --hidden (24 Oct): started through the helper
    case "$_gc_f" in
        */appimage-wowup.desktop)
            grep -q '^X-GOBLINCAKES-Autostart=true' "$_gc_f" && ! grep -q 'goblincakes-start-hidden' "$_gc_f" \
                && sed -i 's|^Exec=|Exec=/usr/libexec/goblincakes-start-hidden wowupcf -- |' "$_gc_f"
            # GoblinUp (18 Nov): WowUp with its remote debugging port, only for this computer (goblincakes-wowup)
            grep -q '^X-GOBLINCAKES-Autostart=true' "$_gc_f" && ! grep -q -- '--remote-debugging-port' "$_gc_f" \
                && sed -i 's|^Exec=.*|& --remote-debugging-port=9233 --remote-debugging-address=127.0.0.1|' "$_gc_f"
            # Without Chromium's timer brake (25 Nov: hidden WowUp ran GoblinUp's steps every ~20 s)
            grep -q '^X-GOBLINCAKES-Autostart=true' "$_gc_f" && ! grep -q -- '--disable-background-timer-throttling' "$_gc_f" \
                && sed -i 's|^Exec=.*|& --disable-background-timer-throttling|' "$_gc_f" ;;
    esac
done

# VS Code left the image on 11 Oct (now Microsoft's own build in the home folder, from
# Config). Those who used the old one get the new one once, in the background (the
# download mustn't hold up the login); tried again at the next login if there's no network.
_gc_flag="$_gc_state/vscode-home"
if [ ! -e "$_gc_flag" ]; then
    if [ -x "$HOME/.local/share/vscode/code" ] || { [ ! -d "$HOME/.vscode" ] && [ ! -d "${XDG_CONFIG_HOME:-$HOME/.config}/Code" ]; }; then
        mkdir -p "$_gc_state" && touch "$_gc_flag"
    else
        setsid sh -c '
            for try in 1 2 3 4 5 6 7 8 9 10; do
                if /usr/libexec/goblincakes-config-install vscode; then
                    mkdir -p "$(dirname "$1")" && touch "$1"
                    notify-send --app-name=GOBLINCAKES --icon=goblincakes "VS Code är på plats" \
                        "VS Code hämtas nu från Microsoft till din hemmapp och uppdateras av goblin update. Dina inställningar och tillägg finns kvar."
                    exit 0
                fi
                sleep 30
            done' sh "$_gc_flag" >/dev/null 2>&1 </dev/null &
    fi
fi

# Ianseo starts when it is opened, no longer at login (1 Jan 2027): its containers waited for the network and
# held up everything that starts with the desktop. Installs from before have the line in their own copies;
# systemd has read them already at this login, so it takes effect from the next one.
_gc_flag="$_gc_state/ianseo-on-open"
if [ ! -e "$_gc_flag" ]; then
    for _gc_now in "$HOME"/.config/containers/systemd/ianseo*; do
        [ -f "$_gc_now" ] && sed -i -e '/^\[Install\]$/d' -e '/^WantedBy=default\.target$/d' "$_gc_now"
    done
    mkdir -p "$_gc_state" && touch "$_gc_flag"
fi

# Web apps whose icon came from a small picture (blurry in AppGrid): a sharper one may
# be in the browser's cache by now, once the site has been opened (no network used)
if ls "$HOME"/.local/share/applications/goblincakes-webapp-*.desktop >/dev/null 2>&1; then
    # Lowest priority: it is not needed while the desktop starts (P9, 12 Nov)
    setsid nice -n 19 ionice -c 3 /usr/libexec/goblincakes-webapp-icon --upgrade >/dev/null 2>&1 </dev/null &
fi

# The accent colour (Config → Utseende): its copies of the Kvantum, GTK and window frame
# themes are made again when GOBLINCAKES' own themes changed (a new version) – before Plasma
# and the programs start
if [ -e "${XDG_CONFIG_HOME:-$HOME/.config}/goblincakes/accent" ]; then
    /usr/libexec/goblincakes-accent refresh >/dev/null 2>&1
fi

# Firefox i terminalstil (Config → Utseende → Firefox, 25 Nov): a fix in the image's CSS reaches the
# profiles, and a profile made since gets it – only writes where the block differs
if [ -e "${XDG_CONFIG_HOME:-$HOME/.config}/goblincakes/firefox-terminal" ]; then
    /usr/libexec/goblincakes-firefox-terminal sync >/dev/null 2>&1
fi

# Steam switches (goblin frames, MangoHud, the powerful graphics card) also in Steam's own
# "start at login" entry – Steam writes it again from its menu entry when that is switched –
# and Steam starts quietly in the system tray from there (-silent, 28 Oct)
if [ -e "${XDG_CONFIG_HOME:-$HOME/.config}/autostart/steam.desktop" ]; then
    /usr/libexec/goblincakes-tweak apply steam-desktop >/dev/null 2>&1 || :
fi

# Tidier places in Dolphin and the file dialogs (15 Dec): Nätverk, Senaste platser, the system's root and /boot
# hidden, Projekt and Spel added – once; a new user's list exists only after Dolphin or a file dialog has been
# opened, so until then it is tried again at each login (exit 2)
_gc_flag="$_gc_state/dolphin-places"
if [ ! -e "$_gc_flag" ]; then
    /usr/libexec/goblincakes-dolphin-places >/dev/null 2>&1 && mkdir -p "$_gc_state" && touch "$_gc_flag"
fi

unset _gc_look _gc_theme _gc_want _gc_auto _gc_was _gc_now _gc_flag _gc_state _gc_cache _gc_sum _gc_kwinrc _gc_applets
