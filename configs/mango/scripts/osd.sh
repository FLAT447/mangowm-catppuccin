#!/usr/bin/env bash
#
# osd.sh — простой OSD (on-screen display) через notify-send
# Заточен под mangowm + swaync (SwayNotificationCenter), но работает с
# любым notify-daemon, который поддерживает hint "value" (progress bar):
# dunst, swaync, mako (без прогресс-бара, но текст покажет).
#
# Использование:
#   osd.sh volume-up
#   osd.sh volume-down
#   osd.sh volume-mute
#   osd.sh mic-mute
#   osd.sh brightness-up
#   osd.sh brightness-down
#   osd.sh caps-lock          # опционально, см. bind ниже
#   osd.sh player-toggle      # play/pause + OSD с треком
#   osd.sh player-next
#   osd.sh player-prev
#   osd.sh layout-watch       # фоновый демон, слушает смену раскладки через mmsg
#
# Требуются: wpctl (wireplumber), brightnessctl, notify-send, awk, grep
# Для player-*:   playerctl
# Для layout-watch: mmsg (ipc-клиент mango), jq

set -euo pipefail

# Фиксированные replace-id — каждое "направление" осд обновляет одно и то же
# уведомление вместо того, чтобы плодить новые.
ID_VOLUME=91190
ID_MIC=91191
ID_BRIGHTNESS=91192
ID_CAPS=91193
ID_PLAYER=91194
ID_LAYOUT=91195

VOL_STEP="5%"
BRIGHT_STEP="2%"

notify_plain() {
    local id="$1" icon="$2" title="$3" body="$4"
    notify-send \
        --replace-id="$id" \
        --icon="$icon" \
        --app-name="OSD" \
        --expire-time=2500 \
        "$title" "$body"
}

notify_bar() {
    local id="$1" icon="$2" title="$3" value="$4"
    notify-send \
        --replace-id="$id" \
        --icon="$icon" \
        --app-name="OSD" \
        --hint="int:value:${value}" \
        --hint="string:synchronous:osd${id}" \
        --expire-time=1500 \
        "$title" "${value}%"
}

volume_icon() {
    local vol="$1" muted="$2"
    if [ "$muted" = "yes" ] || [ "$vol" -eq 0 ]; then
        echo "audio-volume-muted"
    elif [ "$vol" -lt 33 ]; then
        echo "audio-volume-low"
    elif [ "$vol" -lt 66 ]; then
        echo "audio-volume-medium"
    else
        echo "audio-volume-high"
    fi
}

get_volume_state() {
    # wpctl get-volume @DEFAULT_SINK@ -> "Volume: 0.45" или "Volume: 0.45 [MUTED]"
    local raw vol muted
    raw="$(wpctl get-volume @DEFAULT_SINK@)"
    vol="$(awk '{print $2}' <<<"$raw" | awk '{printf "%d", $1*100}')"
    if grep -q MUTED <<<"$raw"; then
        muted="yes"
    else
        muted="no"
    fi
    echo "$vol $muted"
}

get_mic_state() {
    local raw vol muted
    raw="$(wpctl get-volume @DEFAULT_SOURCE@)"
    vol="$(awk '{print $2}' <<<"$raw" | awk '{printf "%d", $1*100}')"
    if grep -q MUTED <<<"$raw"; then
        muted="yes"
    else
        muted="no"
    fi
    echo "$vol $muted"
}

show_volume() {
    read -r vol muted <<<"$(get_volume_state)"
    local icon
    icon="$(volume_icon "$vol" "$muted")"
    if [ "$muted" = "yes" ]; then
        notify_bar "$ID_VOLUME" "$icon" "Громкость (без звука)" "$vol"
    else
        notify_bar "$ID_VOLUME" "$icon" "Громкость" "$vol"
    fi
}

show_mic() {
    read -r vol muted <<<"$(get_mic_state)"
    local icon
    if [ "$muted" = "yes" ]; then
        icon="microphone-sensitivity-muted"
        notify_bar "$ID_MIC" "$icon" "Микрофон (выкл)" "$vol"
    else
        icon="microphone-sensitivity-high"
        notify_bar "$ID_MIC" "$icon" "Микрофон" "$vol"
    fi
}

show_brightness() {
    local cur max pct
    cur="$(brightnessctl get)"
    max="$(brightnessctl max)"
    pct=$(( cur * 100 / max ))
    notify_bar "$ID_BRIGHTNESS" "display-brightness-symbolic" "Яркость" "$pct"
}

player_icon() {
    local status="$1"
    case "$status" in
        Playing) echo "media-playback-start-symbolic" ;;
        Paused)  echo "media-playback-pause-symbolic" ;;
        *)       echo "media-playback-stop-symbolic" ;;
    esac
}

show_player() {
    if ! command -v playerctl >/dev/null 2>&1; then
        return 0
    fi
    local status artist title icon
    status="$(playerctl status 2>/dev/null || echo "Stopped")"
    if [ "$status" = "Stopped" ] || [ -z "$status" ]; then
        notify_plain "$ID_PLAYER" "media-playback-stop-symbolic" "Плеер" "Нет активного воспроизведения"
        return 0
    fi
    artist="$(playerctl metadata artist 2>/dev/null || true)"
    title="$(playerctl metadata title 2>/dev/null || true)"
    icon="$(player_icon "$status")"
    if [ -n "$artist" ]; then
        notify_plain "$ID_PLAYER" "$icon" "$title" "$artist"
    else
        notify_plain "$ID_PLAYER" "$icon" "${title:-Плеер}" "$status"
    fi
}

# Абревиатура раскладки -> человекочитаемое имя (расширь под свои xkb_rules_layout)
layout_name() {
    case "$1" in
        us|en) echo "English (US)" ;;
        ru)    echo "Русский" ;;
        *)     echo "$1" ;;
    esac
}

show_layout() {
    local raw abbr
    if ! command -v mmsg >/dev/null 2>&1; then
        return 0
    fi
    raw="$(mmsg get keyboardlayout 2>/dev/null || true)"
    abbr="$(grep -oE '[A-Za-z]+' <<<"$raw" | tail -n1)"
    [ -z "$abbr" ] && return 0
    notify_plain "$ID_LAYOUT" "input-keyboard-symbolic" "Раскладка" "$(layout_name "$abbr")"
}

# Фоновый демон: слушает изменения раскладки через mango ipc и шлёт OSD.
# Запускать один раз, например через exec-once в config.conf:
#   exec-once=~/.config/mango/scripts/osd.sh layout-watch
layout_watch_daemon() {
    if ! command -v mmsg >/dev/null 2>&1; then
        echo "mmsg не найден, layout-watch недоступен" >&2
        exit 1
    fi
    mmsg watch keyboardlayout 2>/dev/null | while read -r line; do
        local abbr
        if command -v jq >/dev/null 2>&1; then
            abbr="$(jq -r '.. | strings' <<<"$line" 2>/dev/null | tail -n1)"
        fi
        [ -z "${abbr:-}" ] && abbr="$(grep -oE '[A-Za-z]+' <<<"$line" | tail -n1)"
        [ -z "$abbr" ] && continue
        notify_plain "$ID_LAYOUT" "input-keyboard-symbolic" "Раскладка" "$(layout_name "$abbr")"
    done
}

show_caps() {
    local state
    if [[ "$(cat /sys/class/leds/input*::capslock/brightness 2>/dev/null || echo 0)" == "1" ]]; then
        state=100
        notify_bar "$ID_CAPS" "input-keyboard-symbolic" "Caps Lock включён" "$state"
    else
        state=0
        notify_bar "$ID_CAPS" "input-keyboard-symbolic" "Caps Lock выключен" "$state"
    fi
}

case "${1:-}" in
    volume-up)
        wpctl set-volume @DEFAULT_SINK@ "${VOL_STEP}+" -l 1.0
        show_volume
        ;;
    volume-down)
        wpctl set-volume @DEFAULT_SINK@ "${VOL_STEP}-"
        show_volume
        ;;
    volume-mute)
        wpctl set-mute @DEFAULT_SINK@ toggle
        show_volume
        ;;
    mic-mute)
        wpctl set-mute @DEFAULT_SOURCE@ toggle
        show_mic
        ;;
    brightness-up)
        brightnessctl set "+${BRIGHT_STEP}"
        show_brightness
        ;;
    brightness-down)
        brightnessctl set "${BRIGHT_STEP}-"
        show_brightness
        ;;
    caps-lock)
        show_caps
        ;;
    player-toggle)
        playerctl play-pause
        show_player
        ;;
    player-next)
        playerctl next
        show_player
        ;;
    player-prev)
        playerctl previous
        show_player
        ;;
    layout)
        show_layout
        ;;
    layout-watch)
        layout_watch_daemon
        ;;
    *)
        echo "Usage: $0 {volume-up|volume-down|volume-mute|mic-mute|brightness-up|brightness-down|caps-lock|player-toggle|player-next|player-prev|layout|layout-watch}" >&2
        exit 1
        ;;
esac
