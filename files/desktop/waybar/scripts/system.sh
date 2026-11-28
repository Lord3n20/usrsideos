#!/usr/bin/env bash
set -euo pipefail

THEME="$HOME/.config/rofi/system.rasi"

host="$(hostnamectl --static 2>/dev/null || hostname)"
kernel="$(uname -r)"
uptime_pretty="$(uptime -p 2>/dev/null | sed 's/^up //')"

cpu="$(lscpu 2>/dev/null | awk -F: '/Model name/ {gsub(/^[ \t]+/, "", $2); print $2; exit}')"
cpu="${cpu:-?}"
disk="$(df -h / | awk 'NR==2 {print $3 " / " $2 " (" $5 ")"}')"
mem_total="$(awk '/MemTotal/ {print int($2/1024)}' /proc/meminfo)"
mem_avail="$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo)"
mem_used="$((mem_total - mem_avail))"

ip_dev="$(ip -4 route show default 2>/dev/null | awk '{print $5; exit}')"
if [[ -n "${ip_dev:-}" ]]; then
  ip_addr="$(ip -4 addr show dev "$ip_dev" scope global 2>/dev/null |
    awk '/inet /{print $2}' | cut -d/ -f1 | head -n1)"
fi
ip_addr="${ip_addr:-–}"

shell_name="$(basename "$SHELL")"
if command -v pacman >/dev/null; then pkg_count=$(pacman -Qq | wc -l)
elif command -v xbps-query >/dev/null; then pkg_count=$(xbps-query -l | wc -l)
elif command -v apk >/dev/null; then pkg_count=$(apk info 2>/dev/null | wc -l)
else pkg_count="?"; fi

FG_MAIN="#d6eeee"
FG_MUTED="#6b9494"
HOST_RED="#ff8a1f"
KERNEL_YELLOW="#80ffff"
UPTIME_FG="#00ffff"
CPU_FG="#80ffff"
NET_FG="#00ffff"
SHELL_FG="#80ffff"
PKG_FG="#00ffff"
DISK_FG="#00ffff"

info=$(
  cat <<EOF
<span foreground="$HOST_RED">󰌢</span>  <span foreground="$FG_MAIN"><b>Host:</b></span>     <span foreground="$FG_MUTED">$host</span>
<span foreground="$UPTIME_FG">󰥔</span>  <span foreground="$FG_MAIN"><b>Laufzeit:</b></span> <span foreground="$FG_MUTED">$uptime_pretty</span>
<span foreground="$KERNEL_YELLOW">󰌽</span>  <span foreground="$FG_MAIN"><b>Kernel:</b></span>   <span foreground="$FG_MUTED">$kernel</span>
<span foreground="$CPU_FG">󰻠</span>  <span foreground="$FG_MAIN"><b>CPU:</b></span>      <span foreground="$FG_MUTED">$cpu</span>
<span foreground="$CPU_FG">󰘚</span>  <span foreground="$FG_MAIN"><b>RAM:</b></span>      <span foreground="$FG_MUTED">${mem_used}MiB / ${mem_total}MiB</span>
<span foreground="$DISK_FG">󰋊</span>  <span foreground="$FG_MAIN"><b>Platte:</b></span>   <span foreground="$FG_MUTED">$disk</span>
<span foreground="$NET_FG">󰈀</span>  <span foreground="$FG_MAIN"><b>IP:</b></span>       <span foreground="$FG_MUTED">$ip_addr</span>
<span foreground="$SHELL_FG">󰆍</span>  <span foreground="$FG_MAIN"><b>Shell:</b></span>    <span foreground="$FG_MUTED">$shell_name</span>
<span foreground="$PKG_FG">󰏖</span>  <span foreground="$FG_MAIN"><b>Pakete:</b></span>   <span foreground="$FG_MUTED">$pkg_count</span>
EOF
)

choice="$(
  printf '%s\n' \
    "<span size='17000'></span>" \
    "<span size='17000'>⏻</span>" |
    rofi -dmenu \
      -theme "$THEME" \
      -mesg "$info" \
      -markup-rows \
      -hover-select \
      -p ""
)"

# ohne Passwortabfrage über logind, sonst sudo (fragt im Terminal, falls nötig)
aus() { loginctl "$1" 2>/dev/null || sudo -n "$1" 2>/dev/null || exec kitty -e sudo "$1"; }
case "$choice" in
*""*) aus reboot ;;
*"⏻"*) aus poweroff ;;
*) exit 0 ;;
esac
