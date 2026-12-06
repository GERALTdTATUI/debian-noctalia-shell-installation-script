#!/bin/bash
set -o pipefail

TEMP_FOLDER="$(mktemp -d)"
TEMP_DEB="${TEMP_FOLDER}/steam.deb"

cleanup() {
    echo "Cleaning script archieves"
    rm -rf $TEMP_FOLDER
}
trap cleanup EXIT


echo "Steam Launcher"

echo "Donwloading .deb package"

if ! wget -qO $TEMP_DEB https://cdn.fastly.steamstatic.com/client/installer/steam.deb; then
    echo "Error while downloading Steam"
    exit 1
fi

echo "Installing Steam"

if ! sudo apt install "${TEMP_DEB}" -y; then
    echo "Error during installation of Steam, check if the repo still reachable"
    exit 1
fi

exit 0