#!/usr/bin/env bash
# Waybar, Klick aufs Netz-Symbol: WLAN-Liste in rofi (iwd). Bekannte und offene Netze verbinden
# direkt, neue fragen im Terminal nach dem Passwort. „Erweitert“ öffnet iwctl wie früher.
case ${LC_ALL:-${LC_MESSAGES:-${LANG:-}}} in de*) de=1 ;; *) de=0 ;; esac
t() { if ((de)); then printf '%s' "$1"; else printf '%s' "$2"; fi; }
term=$(command -v kitty || command -v foot)
erweitert() { exec "$term" -e iwctl; }
ohne_farbe() { sed 's/\x1b\[[0-9;]*m//g'; }
melde() { command -v notify-send >/dev/null 2>&1 && notify-send -a WLAN -t 6000 WLAN "$1"; }

command -v rofi >/dev/null 2>&1 || erweitert
dev=$(iwctl station list 2>/dev/null | ohne_farbe | awk '$2 ~ /^(connected|disconnected|connecting|scanning)$/ { print $1; exit }')
[[ -n $dev ]] || erweitert

iwctl station "$dev" scan >/dev/null 2>&1; sleep 2
netze=() art=() zeilen=()
re='^[[:space:]]*(>[[:space:]]+)?(.*[^[:space:]])[[:space:]]+(open|psk|8021x|wep)[[:space:]]+\*+[[:space:]]*$'
while IFS= read -r z; do
	[[ $z =~ $re ]] || continue
	netze+=("${BASH_REMATCH[2]}"); art+=("${BASH_REMATCH[3]}")
	mark=; [[ -n ${BASH_REMATCH[1]} ]] && mark="  ✓"
	schloss="󰌾 "; [[ ${BASH_REMATCH[3]} == open ]] && schloss="   "
	zeilen+=("$schloss${BASH_REMATCH[2]}$mark")
done < <(iwctl station "$dev" get-networks 2>/dev/null | ohne_farbe)
zeilen+=("$(t 'Erweitert (iwctl)' 'Advanced (iwctl)')")

i=$(printf '%s\n' "${zeilen[@]}" | rofi -dmenu -i -no-custom -format i -p WLAN -theme "$HOME/.config/rofi/launcher.rasi") || exit 0
[[ $i =~ ^[0-9]+$ ]] || exit 0
((i < ${#netze[@]})) || erweitert
ssid=${netze[i]}
bekannt=0
iwctl known-networks list 2>/dev/null | ohne_farbe | grep -qF -- "  $ssid  " && bekannt=1
if ((bekannt)) || [[ ${art[i]} == open ]]; then
	if iwctl station "$dev" connect "$ssid" >/dev/null 2>&1; then melde "$(t 'Verbunden mit' 'Connected to') $ssid"
	else melde "$(t 'Verbindung fehlgeschlagen:' 'Connection failed:') $ssid"; fi
elif [[ ${art[i]} == psk ]]; then
	exec "$term" -e bash -c 'iwctl station "$1" connect "$2" || read -rp "$3"' _ "$dev" "$ssid" "$(t 'Fehlgeschlagen. Enter schließt.' 'Failed. Enter closes.')"
else
	erweitert   # Firmennetze (8021x) brauchen eine iwd-Profildatei
fi
