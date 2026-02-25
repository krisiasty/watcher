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
sudo xattr -c "${INSTALL_PATH}" >/dev/null 2>&1 || true

echo "installing launch daemon plist to ${PLIST_DEST_PATH}..."
sudo install -m 644 "${PLIST_SOURCE_PATH}" "${PLIST_DEST_PATH}"
sudo chown root:wheel "${PLIST_DEST_PATH}"
sudo chmod 644 "${PLIST_DEST_PATH}"
sudo xattr -c "${PLIST_DEST_PATH}" >/dev/null 2>&1 || true

echo "validating plist format..."
plutil -lint "${PLIST_DEST_PATH}"

echo "removing any previously loaded service state..."
sudo launchctl bootout system "${PLIST_DEST_PATH}" >/dev/null 2>&1 || true
sudo launchctl bootout "${SERVICE_TARGET}" >/dev/null 2>&1 || true

echo "ensuring service is enabled in launchd overrides..."
sudo launchctl enable "${SERVICE_TARGET}" >/dev/null 2>&1 || true

echo "bootstrapping service ${SERVICE_TARGET}..."
if ! sudo launchctl bootstrap system "${PLIST_DEST_PATH}"; then
  echo "bootstrap failed. collecting diagnostics..." >&2
  sudo ls -l "${PLIST_DEST_PATH}" "${INSTALL_PATH}" >&2 || true
  sudo xattr -l "${PLIST_DEST_PATH}" >&2 || true
  sudo xattr -l "${INSTALL_PATH}" >&2 || true
  plutil -lint "${PLIST_DEST_PATH}" >&2 || true
  sudo launchctl print "${SERVICE_TARGET}" >&2 || true
  sudo launchctl print-disabled system | grep "${SERVICE_LABEL}" >&2 || true
  sudo log show --last 15m --info --debug --style compact --predicate 'process == "launchd" AND (composedMessage CONTAINS[c] "com.user.watcher" OR composedMessage CONTAINS[c] "com.user.watcher.plist")' >&2 || true
  exit 1
fi
sudo launchctl kickstart -k "${SERVICE_TARGET}" || true

echo "done."
echo "follow logs with: tail -f /var/log/watcher.log"
