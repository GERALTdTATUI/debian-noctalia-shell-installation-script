#!/bin/bash
set -o pipefail

TEMP_FOLDER="$(mktemp -d)"

cleanup() {
    echo "Cleaning script archieves"
    rm -rf $TEMP_FOLDER
}
trap cleanup EXIT


echo "Mime-TUI terminal application"

echo "Donwloading mime-tui repo"



git clone https://github.com/bcorrigan/mime-tui
cd mime-tui
cargo build --release
sudo cp target/release/mime-tui /usr/local/bin/




cd $TEMP_FOLDER

if ! git clone https://github.com/bcorrigan/mime-tui; then
    echo "Erro while downloading the extention repo"
    exit 1
fi

cd "${TEMP_FOLDER}/mime-tui"

if ! cargo build --release; then
    echo "Error compiling the mime-tui project"
    exit 1
fi

sudo cp target/release/mime-tui /usr/local/bin/

exit 0