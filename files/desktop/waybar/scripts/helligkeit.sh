#!/bin/bash
# Ersatz für das eingebaute backlight-Modul (wird auf diesem System ohne Grund abgeschaltet).
# Läuft dauerhaft, liest /sys jede Sekunde und gibt nur bei Änderung neu aus.
d=$(ls -d /sys/class/backlight/* 2>/dev/null | head -1)
[[ -n $d ]] || exit 0
icons=(        󰖙)
read -r max < "$d/max_brightness"
alt=
while :; do
	read -r b < "$d/brightness"
	p=$(( (b * 100 + max / 2) / max ))
	if [[ $p != "$alt" ]]; then
		i=$(( p * ${#icons[@]} / 101 ))
		printf '{"text":"%s","tooltip":"Helligkeit: %s %%","percentage":%s}\n' "${icons[i]}" "$p" "$p"
		alt=$p
	fi
	sleep 1
done
