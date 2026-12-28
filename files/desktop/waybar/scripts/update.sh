#!/usr/bin/env bash
# Waybar, Klick aufs Update-Symbol: Updates im Terminal einspielen, danach Symbol neu prüfen.
if [[ ${1:-} != --lauf ]]; then
	exec "$(command -v kitty || command -v foot)" -e "$0" --lauf
fi
if command -v rcyay >/dev/null 2>&1; then rcyay
elif command -v yay >/dev/null 2>&1; then yay
else sudo pacman -Syu; fi
pkill -RTMIN+8 -x waybar
read -rp "Fertig. Enter schließt. "
