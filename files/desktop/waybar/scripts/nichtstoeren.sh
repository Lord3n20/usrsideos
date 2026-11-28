#!/bin/bash
# Bitte nicht stören: mako-Modus do-not-disturb (Abschnitt [mode=do-not-disturb] invisible=1 in ~/.config/mako/config).
# Ohne Argument: Status als JSON für waybar. Mit "toggle": umschalten.

aktiv() { makoctl mode | grep -qx do-not-disturb; }

if [ "$1" = toggle ]; then
	if aktiv; then makoctl mode -r do-not-disturb >/dev/null; else makoctl mode -a do-not-disturb >/dev/null; makoctl dismiss --all; fi
	pkill -RTMIN+17 waybar
	exit
fi

if aktiv; then
	echo '{"text": "󰂛", "class": "an", "tooltip": "Bitte nicht stören: an – Benachrichtigungen sind ausgeblendet"}'
else
	echo '{"text": "󰂚", "class": "aus", "tooltip": "Bitte nicht stören: aus"}'
fi
