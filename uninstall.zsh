#!/usr/bin/env zsh
set -euo pipefail

PROGRAM_NAME="watcher"
INSTALL_PATH="/usr/local/bin/${PROGRAM_NAME}"
PLIST_DEST_PATH="/Library/LaunchDaemons/com.user.watcher.plist"
SERVICE_LABEL="com.user.watcher"
SERVICE_TARGET="system/${SERVICE_LABEL}"

if sudo launchctl print "${SERVICE_TARGET}" >/dev/null 2>&1; then
  echo "stopping and unloading service ${SERVICE_TARGET}..."
  sudo launchctl bootout "${SERVICE_TARGET}" || true
  sudo launchctl disable "${SERVICE_TARGET}" || true
else
  echo "service ${SERVICE_TARGET} is not loaded."
fi

if [[ -f "${PLIST_DEST_PATH}" ]]; then
  echo "removing plist ${PLIST_DEST_PATH}..."
  sudo rm -f "${PLIST_DEST_PATH}"
else
  echo "plist ${PLIST_DEST_PATH} not found."
fi

###
### uncomment below lines if you also want to remove the binary
###

# if [[ -f "${INSTALL_PATH}" ]]; then
#   echo "removing binary ${INSTALL_PATH}..."
#   sudo rm -f "${INSTALL_PATH}"
# else
#   echo "binary ${INSTALL_PATH} not found."
# fi

echo "uninstall complete."
