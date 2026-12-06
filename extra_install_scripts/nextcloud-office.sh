#!/bin/bash
set -o pipefail

TEMP_FOLDER="$(mktemp -d)"
TEMP_DEB="${TEMP_FOLDER}/office.deb"

cleanup() {
    echo "Cleaning script archieves"
    rm -rf $TEMP_FOLDER
}
trap cleanup EXIT


echo "Nextcloud office (Euro office)"

echo "Donwloading .deb package"

if ! wget -qO $TEMP_DEB https://download.nextcloud.com/office/desktopeditors/Nextcloud-Office-DesktopEditors-latest-linux-x64.deb; then
    echo "Error while downloading Nextcloud office"
    exit 1
fi

echo "Installing Nextcloud office"

if ! sudo apt install "${TEMP_DEB}" -y; then
    echo "Error during installation of Nextcloud office, check if the repo still reachable"
    exit 1
fi

exit 0