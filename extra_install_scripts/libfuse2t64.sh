#!/bin/bash
set -o pipefail

TEMP_FOLDER="$(mktemp -d)"
TEMP_DEB="${TEMP_FOLDER}/libfuse2t64.deb"

cleanup() {
    echo "Cleaning script archieves"
    rm -rf $TEMP_FOLDER
}
trap cleanup EXIT


echo "Libfuse 2 legacy support (trixie .deb package)"

echo "Donwloading .deb package"

if ! wget -qO $TEMP_DEB http://ftp.debian.org/debian/pool/main/f/fuse/libfuse2t64_2.9.9-9_amd64.deb; then
    echo "Error while downloading Libfuset264"
    exit 1
fi

echo "Installing Libfuset264"

if ! sudo apt install "${TEMP_DEB}" -y; then
    echo "Error during installation of Libfuset264, check if the repo still reachable"
    exit 1
fi

exit 0