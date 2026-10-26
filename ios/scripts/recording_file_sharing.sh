#!/bin/sh
# Shows the app's Documents folder in the Files app only in recording-mode
# builds (--dart-define=RECORDING_MODE=true), so landmark fixtures can be
# copied off the phone by hand (D10, D11). Normal builds never get these
# keys, so nothing the app stores is exposed in Files (NF-4).
#
# Runs as an Xcode build phase after Flutter's "Thin Binary" phase and edits
# the built Info.plist. Flutter passes dart-defines to Xcode as DART_DEFINES:
# comma-separated, each base64-encoded.
set -e

PLIST="${TARGET_BUILD_DIR}/${INFOPLIST_PATH}"
BUDDY=/usr/libexec/PlistBuddy

enabled=NO
for define in $(echo "${DART_DEFINES}" | tr ',' ' '); do
  if [ "$(echo "${define}" | base64 --decode 2>/dev/null)" = "RECORDING_MODE=true" ]; then
    enabled=YES
  fi
done

for key in UIFileSharingEnabled LSSupportsOpeningDocumentsInPlace; do
  "${BUDDY}" -c "Delete :${key}" "${PLIST}" 2>/dev/null || true
  if [ "${enabled}" = YES ]; then
    "${BUDDY}" -c "Add :${key} bool true" "${PLIST}"
  fi
done
echo "Recording file sharing: ${enabled}"
if [ "${enabled}" = YES ] && [ "${CONFIGURATION}" = Release ]; then
  echo "warning: Release build with RECORDING_MODE=true. Rebuild with flutter build (no flag) for a normal release."
fi
