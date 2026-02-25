#!/usr/bin/env zsh
set -euo pipefail

PROGRAM_NAME="watcher"
INSTALL_PATH="/usr/local/bin/${PROGRAM_NAME}"
PLIST_SOURCE_PATH="watcher.plist"
PLIST_DEST_PATH="/Library/LaunchDaemons/com.user.watcher.plist"
SERVICE_LABEL="com.user.watcher"
SERVICE_TARGET="system/${SERVICE_LABEL}"

if ! command -v go >/dev/null 2>&1; then
  echo "error: go is not installed or not in PATH" >&2
  exit 1
fi

if [[ ! -f "${PLIST_SOURCE_PATH}" ]]; then
  echo "error: plist file not found at ${PLIST_SOURCE_PATH}" >&2
  exit 1
fi

echo "downloading Go dependencies..."
go mod download

echo "building ${PROGRAM_NAME}..."
go build -o "${PROGRAM_NAME}" .

echo "installing binary to ${INSTALL_PATH}..."
sudo install -m 755 "${PROGRAM_NAME}" "${INSTALL_PATH}"

echo "installing launch daemon plist to ${PLIST_DEST_PATH}..."
sudo install -m 644 "${PLIST_SOURCE_PATH}" "${PLIST_DEST_PATH}"
sudo chown root:wheel "${PLIST_DEST_PATH}"

if sudo launchctl print "${SERVICE_TARGET}" >/dev/null 2>&1; then
  echo "service already loaded, booting out ${SERVICE_TARGET}..."
  sudo launchctl bootout "${SERVICE_TARGET}" || true
fi

echo "bootstrapping service ${SERVICE_TARGET}..."
sudo launchctl bootstrap system "${PLIST_DEST_PATH}"
sudo launchctl enable "${SERVICE_TARGET}" || true
sudo launchctl kickstart -k "${SERVICE_TARGET}" || true

echo "done."
echo "follow logs with: tail -f /var/log/watcher.log"
