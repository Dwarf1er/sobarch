#!/bin/bash
# Start or stop the Moonshine streaming host, or open its control panel.
# Moonshine starts at boot (moonshine-enable.sh); Stop lasts until the next
# boot. No password: sobarch-scripts ships a polkit rule for the user's own
# moonshine@ unit, and a drop-in that writes its config before each start.

source "$HOME/.config/hypr/scripts/menu-lib.sh"

MENU_TITLE="sobarch: remote access"
MENU_ICON="plug.svg"

UNIT="moonshine@$USER.service"

running() { systemctl is-active --quiet "$UNIT"; }

# reset-failed so quick repeated toggles don't trip systemd's start limit.
start_moonshine() {
    systemctl reset-failed "$UNIT" 2>/dev/null
    systemctl start "$UNIT"
}

stop_moonshine() { systemctl stop "$UNIT"; }

selected=""
while :; do
    menu_reset
    if running; then
        menu_add toggle "Stop Moonshine" x.svg "until the next boot"
        mesg="Moonshine running"
    else
        menu_add toggle "Start Moonshine" plug.svg
        mesg="Moonshine stopped"
    fi
    menu_add panel "Open Control Panel" world.svg "pair devices, apps, logs"

    menu_show remote "$mesg" "$selected" || break
    selected="$MENU_ID"
    case "$MENU_ID" in
        toggle)
            if running; then
                menu_progress "Stopping Moonshine..." "Moonshine stopped." stop_moonshine
            else
                menu_progress "Starting Moonshine..." "Moonshine running." start_moonshine
            fi
            ;;
        panel) xdg-open "https://localhost:47990" & menu_done ;;
    esac
done
