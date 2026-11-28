#!/usr/bin/env bash
# Waybar: Symbol erst ab 45 ausstehenden Updates (Arch/UsrsideOS: checkupdates aus pacman-contrib, AUR über yay)
command -v checkupdates >/dev/null 2>&1 || { echo '{"text": ""}'; exit; }
repo=$(checkupdates 2>/dev/null | wc -l)
if command -v yay >/dev/null 2>&1; then aur=$(yay -Qua 2>/dev/null | wc -l); else aur=0; fi
total=$((repo + aur))
if [ "$total" -lt 45 ]; then echo '{"text": ""}'; exit; fi
class=medium; [ "$total" -ge 120 ] && class=high
printf '{"text": "󰚰", "tooltip": "Pakete: %s\\nAUR: %s", "class": "%s"}\n' "$repo" "$aur" "$class"
