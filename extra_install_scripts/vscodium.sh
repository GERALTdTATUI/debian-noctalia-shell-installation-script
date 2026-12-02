#!/bin/bash
set -o pipefail

echo "VScodium installer"

echo "Adding repo key"
if ! wget -qO - https://gitlab.com/paulcarroty/vscodium-deb-rpm-repo/raw/master/pub.gpg \
    | gpg --dearmor \
    | sudo dd of=/usr/share/keyrings/vscodium-archive-keyring.gpg; then
    echo "Error while downloading or installing the VSCodium repository key"
    exit 1
fi

echo "Adding repo sources"

echo -e 'Types: deb\nURIs: https://download.vscodium.com/debs\nSuites: vscodium\nComponents: main\nArchitectures: amd64 arm64\nSigned-by: /usr/share/keyrings/vscodium-archive-keyring.gpg' \
| sudo tee /etc/apt/sources.list.d/vscodium.sources

echo "Installing VScodium"

if ! sudo apt update || ! sudo apt install codium -y; then
    echo "Error during installation of VScodium, check if the repo still reachable"
    exit 1
fi