#!/bin/bash
# Flugmodus: alle Funkgeräte (WLAN, Bluetooth, …) per rfkill aus/an.
# Ohne Argument: Status als JSON für waybar. Mit "toggle": umschalten.
# Bluetooth-Zustand vor dem Flugmodus wird gemerkt und danach wiederhergestellt.

export LC_ALL=C

STATE="${XDG_STATE_HOME:-$HOME/.local/state}/flugmodus-bt"

aktiv() { ! rfkill -n -o SOFT | grep -q unblocked; }

if [ "$1" = toggle ]; then
	if aktiv; then
		rfkill unblock wlan
		[ "$(cat "$STATE" 2>/dev/null)" = an ] && rfkill unblock bluetooth
		rm -f "$STATE"
	else
		mkdir -p "$(dirname "$STATE")"
		rfkill -n -o TYPE,SOFT | grep -q '^bluetooth *unblocked' && echo an >"$STATE" || echo aus >"$STATE"
		rfkill block all
	fi
	pkill -RTMIN+9 waybar
	pkill -RTMIN+11 waybar 2>/dev/null
	pkill -RTMIN+14 waybar 2>/dev/null
	exit
fi

if aktiv; then
	echo '{"text": "󰀝", "class": "an", "tooltip": "Flugmodus an"}'
else
	echo '{"text": "󰀝", "class": "aus", "tooltip": "Flugmodus aus"}'
fi
