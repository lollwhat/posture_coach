#!/bin/sh
# Run every build, including an incremental switch back to normal TTS.
set -eu
out="${TARGET_BUILD_DIR:?}/${UNLOCALIZED_RESOURCES_FOLDER_PATH:?}/Heart.bank"
bank="${SRCROOT:?}/../.build/heart/Heart.bank"
rm -f "$out"
enabled=no
for define in $(echo "${DART_DEFINES:-}" | tr ',' ' '); do
  case "$(echo "$define" | base64 --decode 2>/dev/null)" in
    HEART_VOICE=true) enabled=yes ;;
    HEART_VOICE=*) exit 0 ;; # Any non-true value vetoes the entire build.
  esac
done
if [ "$enabled" = yes ]; then
  if [ -s "$bank" ]; then
    cp "$bank" "$out"
    echo "warning: Private Heart voice candidate. Do not distribute."
  else
    echo "warning: Local Heart bank missing. Using system speech."
  fi
fi
