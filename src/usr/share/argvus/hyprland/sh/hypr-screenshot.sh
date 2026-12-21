#!/usr/bin/env sh

# shellcheck disable=SC1091
if [ "${1:-}" = "--video-full-status" ] && [ -z "${ARGVUS_BOOTSTRAP:-}" ]; then
  _argvus_skip_app_defaults=1
fi
ARGVUS_BOOTSTRAP="${ARGVUS_BOOTSTRAP:-${ARGVUS_SYSTEM_CONFIG:-/usr/share/argvus}/session/sh/bootstrap.sh}"
. "$ARGVUS_BOOTSTRAP"

STATE_FILE="$HYPR_CACHE_DIR/gpu-screen-recorder.state"
OUTPUT_FILE="$HYPR_CACHE_DIR/gpu-screen-recorder.output"
RECORDING_UNIT="argvus-screen-recorder.service"

recording_active() {
  systemctl --user is-active --quiet "$RECORDING_UNIT" 2>/dev/null
}

if [ "${1:-}" = "--video-full-status" ]; then
  if recording_active; then
    STATE=$(cat "$STATE_FILE" 2>/dev/null)

    if [ "$STATE" = "paused" ]; then
      echo "{\"text\":\"<span font_family='Symbols Nerd Font Mono'></span>\",\"tooltip\":\"$(argvus_tr hyprland screenshot.recording.paused)\",\"class\":\"paused\"}"
    else
      echo "{\"text\":\"<span font_family='Symbols Nerd Font Mono'></span>\",\"tooltip\":\"$(argvus_tr hyprland screenshot.recording.started)\",\"class\":\"recording\"}"
    fi
  else
    echo "{\"text\":\"<span font_family='Symbols Nerd Font Mono'></span>\",\"tooltip\":\"$(argvus_tr hyprland screenshot.recording.none)\",\"class\":\"stopped\"}"
  fi
  exit
fi

PICTURES=$(xdg-user-dir PICTURES)
VIDEOS=$(xdg-user-dir VIDEOS)

FOLDER_IMAGES="$(argvus_tr hyprland screenshot.folder.images)"
FILENAME_IMAGE="$(argvus_tr hyprland screenshot.filename.image)"
FOLDER_VIDEOS="$(argvus_tr hyprland screenshot.folder.videos)"
FILENAME_VIDEO="$(argvus_tr hyprland screenshot.filename.video)"
MSG_RECORDING_STARTED="$(argvus_tr hyprland screenshot.recording.started)"
MSG_RECORDING_PAUSED="$(argvus_tr hyprland screenshot.recording.paused)"
MSG_RECORDING_RESUMED="$(argvus_tr hyprland screenshot.recording.resumed)"
MSG_RECORDING_STOPED="$(argvus_tr hyprland screenshot.recording.saved)"
MSG_NO_RECORDING="$(argvus_tr hyprland screenshot.recording.none)"
MSG_RECORDING_FAILED="$(argvus_tr hyprland screenshot.recording.failed)"

mkdir -p "$PICTURES/$FOLDER_IMAGES" "$VIDEOS/$FOLDER_VIDEOS"

PATH_IMAGES="$PICTURES/$FOLDER_IMAGES"
FILENAME_IMAGE_DATETIME="$FILENAME_IMAGE $(date +%Y-%m-%d_%H-%M-%S).png"
PATH_VIDEOS="$VIDEOS/$FOLDER_VIDEOS"
FILENAME_VIDEO_DATETIME="$FILENAME_VIDEO $(date +%Y-%m-%d_%H-%M-%S).mkv"

recording_signal() {
  systemctl --user kill --kill-whom=main --signal="$1" "$RECORDING_UNIT" >/dev/null 2>&1
}

recording_name() {
  _recording_path=$(cat "$OUTPUT_FILE" 2>/dev/null || true)
  if [ -n "$_recording_path" ]; then
    basename "$_recording_path"
  else
    printf '%s\n' "$FILENAME_VIDEO_DATETIME"
  fi
}

microphone_available_and_unmuted() {
  command -v pactl >/dev/null 2>&1 || return 1

  _microphone=$(pactl get-default-source 2>/dev/null) || return 1
  [ -n "$_microphone" ] || return 1
  case "$_microphone" in
    *.monitor) return 1 ;;
  esac

  pactl list short sources 2>/dev/null | awk -v source="$_microphone" '$2 == source { found = 1 } END { exit !found }' || return 1
  LC_ALL=C pactl get-source-mute "$_microphone" 2>/dev/null | grep -Eq ':[[:space:]]*no[[:space:]]*$'
}

wait_until_recording_is_stable() {
  _attempt=0
  while [ "$_attempt" -lt 20 ]; do
    recording_active || return 1
    sleep 0.1
    _attempt=$((_attempt + 1))
  done
}

for OLD_NAME in "Capturas de tela" "Screenshots"; do
  [ "$OLD_NAME" = "$FOLDER_IMAGES" ] && continue
  OLD_DIR="$PICTURES/$OLD_NAME"
  [ -d "$OLD_DIR" ] || continue
  TARGET_DIR="$PICTURES/$FOLDER_IMAGES"
  if [ ! -d "$TARGET_DIR" ]; then
    mv "$OLD_DIR" "$TARGET_DIR"
  else
    mv "$OLD_DIR"/* "$TARGET_DIR"/ 2>/dev/null
    rmdir "$OLD_DIR" 2>/dev/null
  fi
done

for OLD_NAME in "Gravações de tela" "Screen recordings"; do
  [ "$OLD_NAME" = "$FOLDER_VIDEOS" ] && continue
  OLD_DIR="$VIDEOS/$OLD_NAME"
  [ -d "$OLD_DIR" ] || continue
  TARGET_DIR="$VIDEOS/$FOLDER_VIDEOS"
  if [ ! -d "$TARGET_DIR" ]; then
    mv "$OLD_DIR" "$TARGET_DIR"
  else
    mv "$OLD_DIR"/* "$TARGET_DIR"/ 2>/dev/null
    rmdir "$OLD_DIR" 2>/dev/null
  fi
done

case "$1" in
  # Options image
  --image-region)
    hyprshot -m region -o "$PATH_IMAGES" -f "$FILENAME_IMAGE_DATETIME"
    _image_path="$PATH_IMAGES/$FILENAME_IMAGE_DATETIME"
    # Cancelling the selection (Esc) writes no file: there is nothing to annotate.
    [ -f "$_image_path" ] || exit 0
    satty --filename "$_image_path"
    ;;

  --image-full)
    # Capture the whole active monitor immediately, without any mouse selection.
    hyprshot -m active -m output -o "$PATH_IMAGES" -f "$FILENAME_IMAGE_DATETIME"
    ;;

  --image-window)
    hyprshot -m window -o "$PATH_IMAGES" -f "$FILENAME_IMAGE_DATETIME"
    ;;

  # Options video
  --video-full)
    if recording_active; then
      STATE=$(cat "$STATE_FILE" 2>/dev/null)

      # Recording paused
      if [ "$STATE" = "recording" ]; then
        recording_signal SIGUSR2
        echo paused > "$STATE_FILE"
        notify-send -a ARGVUS -i media-record "$(recording_name)" "$MSG_RECORDING_PAUSED"

      # Recording resumed
      elif [ "$STATE" = "paused" ]; then
        recording_signal SIGUSR2
        echo recording > "$STATE_FILE"
        notify-send -a ARGVUS -i media-record "$(recording_name)" "$MSG_RECORDING_RESUMED"
      fi

    # Recording started
    else
      CAPTURE_OUTPUT=$(hyprctl monitors -j 2>/dev/null | jq -r \
        '(map(select(.focused == true))[0].name // .[0].name // empty)')
      if [ -z "$CAPTURE_OUTPUT" ]; then
        notify-send -a ARGVUS -i media-record "$MSG_RECORDING_FAILED"
        exit 1
      fi

      VIDEO_PATH="$PATH_VIDEOS/$FILENAME_VIDEO_DATETIME"
      set -- gpu-screen-recorder \
        -w "$CAPTURE_OUTPUT" \
        -f 60 \
        -a default_output
      if microphone_available_and_unmuted; then
        set -- "$@" -a default_input
      fi
      set -- "$@" \
        -fallback-cpu-encoding yes \
        -o "$VIDEO_PATH"

      systemctl --user reset-failed "$RECORDING_UNIT" >/dev/null 2>&1 || true
      if ! systemd-run --user --quiet --collect \
        --unit="$RECORDING_UNIT" \
        --property=Type=exec \
        -- "$@"; then
        rm -f "$STATE_FILE" "$OUTPUT_FILE"
        notify-send -a ARGVUS -i media-record "$MSG_RECORDING_FAILED"
        exit 1
      fi

      echo "$VIDEO_PATH" > "$OUTPUT_FILE"
      echo recording > "$STATE_FILE"
      if ! wait_until_recording_is_stable; then
        rm -f "$STATE_FILE" "$OUTPUT_FILE"
        notify-send -a ARGVUS -i media-record "$MSG_RECORDING_FAILED"
        exit 1
      fi
      notify-send -a ARGVUS -i media-record "$FILENAME_VIDEO_DATETIME" "$MSG_RECORDING_STARTED"
    fi
    ;;

  --video-full-stop)
    if recording_active; then
      RECORDING_NAME=$(recording_name)
      recording_signal SIGINT
      rm -f "$STATE_FILE" "$OUTPUT_FILE"
      notify-send -a ARGVUS -i media-record "$RECORDING_NAME" "$MSG_RECORDING_STOPED"
    else
      rm -f "$STATE_FILE" "$OUTPUT_FILE"
      notify-send -a ARGVUS -i media-record "$FILENAME_VIDEO_DATETIME" "$MSG_NO_RECORDING"
    fi
    ;;
esac
