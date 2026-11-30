#!/bin/bash
# Ersatz für das eingebaute backlight-Modul (wird auf diesem System ohne Grund abgeschaltet).
# Läuft dauerhaft und gibt nur bei Änderung neu aus: der Kernel schickt bei jeder Helligkeitsänderung
# ein uevent (backlight change), udevadm monitor reicht es weiter. Ohne udevadm: jede Sekunde nachsehen.
d=$(ls -d /sys/class/backlight/* 2>/dev/null | head -1)
[[ -n $d ]] || exit 0
icons=(        󰖙)
read -r max < "$d/max_brightness"
alt=
zeigen() {
	read -r b < "$d/brightness"
	p=$(( (b * 100 + max / 2) / max ))
	[[ $p == "$alt" ]] && return
	i=$(( p * ${#icons[@]} / 101 ))
	printf '{"text":"%s","tooltip":"Helligkeit: %s %%","percentage":%s}\n' "${icons[i]}" "$p" "$p"
	alt=$p
}
zeigen
if command -v udevadm >/dev/null; then
	while read -r _; do zeigen; done < <(udevadm monitor --kernel --subsystem-match=backlight 2>/dev/null | grep --line-buffered ' change ')
else
	while sleep 1; do zeigen; done
fi
