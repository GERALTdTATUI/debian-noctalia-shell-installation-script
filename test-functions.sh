#!/bin/bash

# Interactive test runner for individual functions in install.sh.
# Run from the extracted project directory: ./test-functions.sh

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
INSTALLER_PATH="${SCRIPT_DIR}/install.sh"

if [[ ! -f "$INSTALLER_PATH" ]]; then
    echo "Error: install.sh was not found."
    exit 1
fi

if ! command -v sudo >/dev/null 2>&1; then
    echo "Error: sudo is not installed."
    exit 1
fi

if ! sudo -v; then
    echo "Error: sudo privileges are unavailable."
    exit 1
fi

# Load variables and function definitions without executing the full installer.
export NOCTALIA_FUNCTIONS_ONLY=true
source "$INSTALLER_PATH" || exit 1

test_software_managers() {
    (( ${#software_managers[@]} )) || { echo "No software managers configured; skipping."; return 0; }
    install "${software_managers[@]}"
}

test_software_stores() {
    (( ${#software_stores[@]} )) || { echo "No software stores configured; skipping."; return 0; }
    install "${software_stores[@]}"
}

test_software_extras() {
    (( ${#software_extras[@]} )) || { echo "No extra software configured; skipping."; return 0; }
    install "${software_extras[@]}"
}

test_flatpaks() {
    (( ${#flatpaks[@]} )) || { echo "No Flatpaks configured; skipping."; return 0; }
    flatpak install --noninteractive "${flatpaks[@]}"
}

test_custom_commands() {
    local command
    for command in "${installed_through_command[@]}"; do
        echo "Running custom command: $command"
        bash -c "$command" || echo "Warning: custom command failed; continuing."
    done
}

test_extra_scripts() {
    local script
    for script in "$SCRIPT_DIR"/extra_install_scripts/*; do
        [[ -f "$script" ]] || continue
        echo "Running extra script: $script"
        "$script" || echo "Warning: extra script failed; continuing."
    done
}

run_test() {
    local function_name="$1"
    local confirmation="${2:-}"

    if [[ -n "$confirmation" ]]; then
        echo
        echo "WARNING: $confirmation"
        read -r -p "Type YES to continue: " answer
        [[ "$answer" == "YES" ]] || {
            echo "Cancelled."
            return 0
        }
    fi

    echo
    echo "Running: $function_name"
    echo "----------------------------------------"

    "$function_name"
    local status=$?

    echo "----------------------------------------"
    if (( status == 0 )); then
        echo "Result: $function_name finished with exit code 0"
    else
        echo "Result: $function_name failed with exit code $status"
    fi
    return "$status"
}

while true; do
    echo
    echo "========== NOCTALIA FUNCTION TESTER =========="
    echo " 1) install_essential"
    echo " 2) install_firmware"
    echo " 3) install_updates"
    echo " 4) install_de_shell"
    echo " 5) install_appimage_launcher"
    echo " 6) install_appimages"
    echo " 7) install_flathub"
    echo " 8) grub_boot_splash_update"
    echo " 9) configure_plymouth_theme"
    echo "10) download_wallpapers"
    echo "11) install_default_de_configs"
    echo "12) software_managers package group"
    echo "13) software_stores package group"
    echo "14) software_extras package group"
    echo "15) Flatpak package group"
    echo "16) custom commands from packages.list"
    echo "17) scripts in extra_install_scripts/"
    echo " 0) Exit"
    echo "=============================================="
    read -r -p "Select a function to test: " choice

    case "$choice" in
        1) run_test install_essential ;;
        2) run_test install_firmware "This changes /etc/network/interfaces and installs firmware packages." ;;
        3) run_test install_updates "This runs apt update/upgrade, installs packages, writes ~/.bashrc and may reboot the machine." ;;
        4) run_test install_de_shell "This adds the Noctalia APT repository and installs desktop components." ;;
        5) run_test install_appimage_launcher ;;
        6) run_test install_appimages ;;
        7) run_test install_flathub ;;
        8) run_test grub_boot_splash_update "This modifies /etc/default/grub and may regenerate GRUB configuration." ;;
        9) run_test configure_plymouth_theme "This changes the system's default Plymouth theme." ;;
        10) run_test download_wallpapers ;;
        11) run_test install_default_de_configs "This copies home_folder contents into the current user's HOME and may overwrite matching files." ;;
        12) run_test test_software_managers "This installs the configured software manager packages." ;;
        13) run_test test_software_stores "This installs the configured software store packages." ;;
        14) run_test test_software_extras "This installs the configured extra APT packages." ;;
        15) run_test test_flatpaks "This installs the configured Flatpak applications." ;;
        16) run_test test_custom_commands "This executes commands defined in packages.list, which may download and run remote scripts." ;;
        17) run_test test_extra_scripts "This executes every script in extra_install_scripts/." ;;
        0) echo "Exiting."; break ;;
        *) echo "Invalid option." ;;
    esac
done
