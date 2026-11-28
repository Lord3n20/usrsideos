#!/usr/bin/env bash
# Lautstärke der Standardausgabe ändern (Scrollen auf dem Lautstärke-Symbol) .
# Aufruf: lautstaerke.sh hoch|runter|stumm
SINK=@DEFAULT_SINK@
case "${1:-}" in
  hoch)   pactl set-sink-mute "$SINK" 0
          v=$(pactl get-sink-volume "$SINK" | grep -oP '\d+(?=%)' | head -1)
          (( v + 5 > 100 )) && pactl set-sink-volume "$SINK" 100% || pactl set-sink-volume "$SINK" +5% ;;
  runter) pactl set-sink-volume "$SINK" -5% ;;
  stumm)  pactl set-sink-mute "$SINK" toggle ;;
  *) exit 1 ;;
esac
