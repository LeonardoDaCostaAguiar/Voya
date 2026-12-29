#!/bin/bash
set +e

SCRIPT_DIR="$(cd "$(dirname "$0")" 2>/dev/null && pwd)"
SELECTOR="$SCRIPT_DIR/select_simulator.py"
DEVICE_ID=""
LAYER=""

valid_udid() {
  printf '%s' "$1" | grep -Eq '^[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}$'
}

boot_with_timeout() {
  xcrun simctl bootstatus "$1" -b 2>/dev/null &
  BOOT_PID=$!
  WAITED=0
  while kill -0 "$BOOT_PID" 2>/dev/null; do
    if [ "$WAITED" -ge 180 ]; then
      kill "$BOOT_PID" 2>/dev/null
      wait "$BOOT_PID" 2>/dev/null
      return 1
    fi
    sleep 2
    WAITED=$((WAITED + 2))
  done
  wait "$BOOT_PID"
}

DEVICES_JSON="$(xcrun simctl list devices available -j 2>/dev/null)"

if [ -n "$DEVICES_JSON" ] && [ -f "$SELECTOR" ]; then
  CANDIDATE="$(printf '%s' "$DEVICES_JSON" | python3 "$SELECTOR" best 2>/dev/null)"
  if valid_udid "$CANDIDATE"; then
    DEVICE_ID="$CANDIDATE"
    LAYER="deterministic selector (newest iPhone)"
  fi
fi

if [ -z "$DEVICE_ID" ] && [ -n "$DEVICES_JSON" ] && [ -f "$SELECTOR" ]; then
  CANDIDATE="$(printf '%s' "$DEVICES_JSON" | python3 "$SELECTOR" first 2>/dev/null)"
  if valid_udid "$CANDIDATE"; then
    DEVICE_ID="$CANDIDATE"
    LAYER="first available iPhone from simctl JSON"
  fi
fi

if [ -z "$DEVICE_ID" ]; then
  CANDIDATE="$(xcrun simctl list devices available 2>/dev/null | grep -m 1 'iPhone' | grep -oE '[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}' | head -n 1)"
  if valid_udid "$CANDIDATE"; then
    DEVICE_ID="$CANDIDATE"
    LAYER="first iPhone from simctl text list"
  fi
fi

if [ -z "$DEVICE_ID" ]; then
  echo "No available iPhone simulator found. Trying to create one."
  RUNTIMES_JSON="$(xcrun simctl list runtimes -j 2>/dev/null)"
  RUNTIME_ID=""
  if [ -n "$RUNTIMES_JSON" ] && [ -f "$SELECTOR" ]; then
    RUNTIME_ID="$(printf '%s' "$RUNTIMES_JSON" | python3 "$SELECTOR" runtime 2>/dev/null)"
  fi
  if [ -z "$RUNTIME_ID" ]; then
    echo "::error::No iOS simulator runtime is installed on this Mac, so no iPhone simulator can be created."
    echo "Install an iOS simulator runtime in Xcode (Settings > Components) and run the CI again."
    echo "Installed runtimes reported by simctl:"
    xcrun simctl list runtimes 2>/dev/null || echo "(xcrun simctl list runtimes failed)"
    exit 1
  fi
  echo "Newest installed iOS runtime: $RUNTIME_ID"
  DEVICE_TYPES_JSON="$(xcrun simctl list devicetypes -j 2>/dev/null)"
  DEVICE_TYPES=""
  if [ -n "$DEVICE_TYPES_JSON" ] && [ -f "$SELECTOR" ]; then
    DEVICE_TYPES="$(printf '%s' "$DEVICE_TYPES_JSON" | python3 "$SELECTOR" devicetypes 2>/dev/null)"
  fi
  if [ -z "$DEVICE_TYPES" ]; then
    echo "::error::No iPhone device type is available for runtime $RUNTIME_ID."
    echo "Check the Xcode installation on this Mac and run the CI again."
    exit 1
  fi
  CREATE_LOG="$(mktemp)"
  while IFS="$(printf '\t')" read -r DEVICE_TYPE_ID DEVICE_TYPE_NAME; do
    [ -n "$DEVICE_TYPE_ID" ] || continue
    echo "Creating simulator: Voya CI ($DEVICE_TYPE_NAME) on $RUNTIME_ID"
    CANDIDATE="$(xcrun simctl create "Voya CI" "$DEVICE_TYPE_ID" "$RUNTIME_ID" 2>"$CREATE_LOG")"
    if valid_udid "$CANDIDATE"; then
      DEVICE_ID="$CANDIDATE"
      LAYER="created simulator ($DEVICE_TYPE_NAME, $RUNTIME_ID)"
      break
    fi
    echo "Could not create $DEVICE_TYPE_NAME: $(cat "$CREATE_LOG" 2>/dev/null)"
  done <<EOF
$DEVICE_TYPES
EOF
  rm -f "$CREATE_LOG"
  if [ -z "$DEVICE_ID" ]; then
    echo "::error::simctl could not create an iPhone simulator on runtime $RUNTIME_ID with any known device type."
    echo "Check the Xcode installation and simulator runtimes on this Mac and run the CI again."
    exit 1
  fi
  echo "Booting created simulator $DEVICE_ID"
  xcrun simctl boot "$DEVICE_ID" 2>/dev/null || true
  boot_with_timeout "$DEVICE_ID" || echo "Warning: bootstatus did not confirm boot within 180s; xcodebuild will boot the simulator."
fi

DESTINATION="platform=iOS Simulator,id=$DEVICE_ID,arch=arm64"
xcrun simctl list devices 2>/dev/null | grep "$DEVICE_ID" || true

echo "Simulator selection layer: $LAYER"
echo "Destination: $DESTINATION"

if [ -n "$GITHUB_ENV" ]; then
  {
    echo "DESTINATION=$DESTINATION"
    echo "SIMULATOR_ID=$DEVICE_ID"
  } >> "$GITHUB_ENV" || echo "Warning: could not write to GITHUB_ENV"
fi

exit 0
