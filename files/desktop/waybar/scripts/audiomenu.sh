#!/usr/bin/env bash
# Audio-Ausgabe pro Programm wählen (Rofi-Menü für das pulseaudio-Modul).
# Ein Menü, ein Klick: unter jedem Programm stehen die Geräte, das aktive ist hervorgehoben.
# Klick auf ein Gerät unter einem Programm: dorthin verschieben UND Lautstärke auf 100 % zurück.
# Lautstärke pro Programm: beim Drüberhovern →/+ bzw. ←/− drücken (unter „Standard“: Lautstärke des Geräts).
# Läuft als Rofi-Skriptmodus: Rofi ruft dieses Skript bei jeder Aktion erneut auf und bleibt
# dabei offen (kein Flackern). ROFI_RETV: 0 = Liste, 1 = Auswahl, 10/11 = lauter/leiser.
# PulseAudio (module-stream-restore) merkt sich Gerät und Lautstärke pro Programm.
set -uo pipefail

THEME="$HOME/.config/rofi/audio.rasi"
SCHRITT=5

appname='(.properties["application.name"] // .properties["application.process.binary"] // "?")'
volpct='(if .mute then "stumm" else (.volume | to_entries[0].value.value_percent | rtrimstr("%")) + " %" end)'
# Ausgänge, die nur hinter einem Filter stecken (HDMI hinter dem EQ von hopd), nicht anzeigen
SICHTBAR='[.[].properties["device.master_device"] // empty] as $m | [.[] | select(.name as $n | $m | index($n) | not)]'
# Wiedergaben ohne die interne Verbindung EQ → HDMI (sonst steht ein Programm „?“ im Menü)
wiedergaben() { pactl -f json list sink-inputs | jq '[.[] | select(.driver | test("ladspa") | not)]'; }
esc() { local s=${1//&/&amp;}; s=${s//</&lt;}; printf '%s' "${s//>/&gt;}"; }

# ---------- Start: Rofi im Skriptmodus öffnen ----------
if [[ -z ${ROFI_RETV:-} ]]; then
  n=$(( $(wiedergaben | jq "[.[] | $appname] | unique | length") + 1 ))
  n=$(( n * ($(pactl -f json list sinks | jq "$SICHTBAR | length") + 1) ))
  exec rofi -show audio -modi "audio:$0" -theme "$THEME" \
    -theme-str "listview { lines: $n; }" -selected-row 1 -hover-select \
    -kb-move-char-back "Control+b" -kb-move-char-forward "Control+f" \
    -kb-custom-1 "Right,plus,KP_Add" -kb-custom-2 "Left,minus,KP_Subtract"
fi

# ---------- Aktion auf der gewählten Zeile (Info: Programm<TAB>Sink) ----------
INPUTS_JSON=$(wiedergaben)
IFS=$'\t' read -r APP TARGET <<<"${ROFI_INFO:-}"

case $ROFI_RETV in
  10|11)
    [[ $ROFI_RETV == 10 ]] && d="+$SCHRITT%" || d="-$SCHRITT%"
    if [[ $APP == "*" ]]; then
      pactl set-sink-mute "$TARGET" 0
      pactl set-sink-volume "$TARGET" "$d"
      v=$(pactl get-sink-volume "$TARGET" | grep -oP '\d+(?=%)' | head -1)
      ((${v:-0} > 100)) && pactl set-sink-volume "$TARGET" 100%
    elif [[ -n $APP ]]; then
      for idx in $(jq -r --arg a "$APP" ".[] | select($appname == \$a) | .index" <<<"$INPUTS_JSON"); do
        pactl set-sink-input-mute "$idx" 0 2>/dev/null
        pactl set-sink-input-volume "$idx" "$d" 2>/dev/null
        v=$(pactl -f json list sink-inputs | jq -r --argjson i "$idx" \
          '.[] | select(.index == $i) | .volume | to_entries[0].value.value_percent | rtrimstr("%")')
        ((${v:-0} > 100)) && pactl set-sink-input-volume "$idx" 100%
      done
      INPUTS_JSON=$(wiedergaben)
    fi ;;
  1)
    if [[ -n $TARGET ]]; then
      [[ $APP == "*" ]] && pactl set-default-sink "$TARGET"
      for idx in $(jq -r --arg a "$APP" ".[] | select(\$a == \"*\" or $appname == \$a) | .index" <<<"$INPUTS_JSON"); do
        pactl move-sink-input "$idx" "$TARGET" 2>/dev/null
        # Klick unter einem Programm setzt seine Lautstärke auf den Standard (100 %) zurück
        if [[ $APP != "*" ]]; then
          pactl set-sink-input-volume "$idx" 100% 2>/dev/null
          pactl set-sink-input-mute "$idx" 0 2>/dev/null
        fi
      done
    fi
    exit 0 ;;   # keine Ausgabe → Rofi schließt
esac

# ---------- Liste ausgeben ----------
SINKS_JSON=$(pactl -f json list sinks | jq "$SICHTBAR")
DEFAULT=$(pactl get-default-sink)
mapfile -t SINK_NAMES < <(jq -r '.[].name' <<<"$SINKS_JSON")
mapfile -t SINK_IDX < <(jq -r '.[].index' <<<"$SINKS_JSON")
mapfile -t SINK_VOL < <(jq -r ".[] | $volpct" <<<"$SINKS_JSON")
mapfile -t SINK_DESCS < <(jq -r '.[] | .description
    | sub(" Digital Stereo \\(HDMI\\)"; " (HDMI)")
    | sub("HDMI-mit-EQ"; "Monitor")' <<<"$SINKS_JSON")
mapfile -t APPS < <(jq -r "[.[] | {app: $appname, sink, vol: $volpct}]
  | unique_by(.app) | .[] | [.app, .sink, .vol] | @tsv" <<<"$INPUTS_JSON")

ROWS=() ACTIVE=()
gruppe() { # $1 = Überschrift, $2 = Programm ("*" = alles), $3 = aktiver Sink
  ROWS+=("$1"$'\x01'"nonselectable")
  local i vol
  for i in "${!SINK_NAMES[@]}"; do
    [[ ${SINK_NAMES[$i]} == "$3" ]] && ACTIVE+=("${#ROWS[@]}")
    vol=""; [[ $2 == "*" ]] && vol="  <span alpha='55%'>${SINK_VOL[$i]}</span>"
    ROWS+=("    $(esc "${SINK_DESCS[$i]}")$vol"$'\x01'"$2"$'\t'"${SINK_NAMES[$i]}")
  done
}
for line in "${APPS[@]}"; do
  IFS=$'\t' read -r app sidx vol <<<"$line"
  cur=""
  for i in "${!SINK_IDX[@]}"; do [[ ${SINK_IDX[$i]} == "$sidx" ]] && cur=${SINK_NAMES[$i]}; done
  gruppe "<b>󰎆 $(esc "$app")</b>  <span alpha='55%'>$vol</span>" "$app" "$cur"
done
gruppe "<b>󰓃 Standard (alle)</b>" "*" "$DEFAULT"

printf '\0use-hot-keys\x1ftrue\n\0markup-rows\x1ftrue\n\0no-custom\x1ftrue\n\0keep-selection\x1ftrue\n'
active=$(IFS=,; echo "${ACTIVE[*]}")
[[ -n $active ]] && printf '\0active\x1f%s\n' "$active"
for r in "${ROWS[@]}"; do
  text=${r%%$'\x01'*} info=${r#*$'\x01'}
  if [[ $info == nonselectable ]]; then printf '%s\0nonselectable\x1ftrue\n' "$text"
  else printf '%s\0info\x1f%s\n' "$text" "$info"; fi
done
