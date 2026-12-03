#!/bin/bash

ARCH=$(uname -m)
DEBIAN_CODENAME=$(. /etc/os-release && echo "$VERSION_CODENAME")
HAS_APPIMAGE_MANAGER=false
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
INSTALLER_PATH="$SCRIPT_DIR/install.sh"
TEMP_DIR="${SCRIPT_DIR}/.tmp"
mkdir -p "${TEMP_DIR}"

if ! command -v sudo >/dev/null 2>&1; then
    echo "Error: sudo is not installed."
    exit 1
fi

if ! sudo -v; then
    echo "Error: sudo privileges are unavailable."
    exit 1
fi

RESUME=false
if [[ "${1:-}" == "--resume" ]]; then RESUME=true; fi



source "$SCRIPT_DIR/packages.list"

msg_show() { echo -e "$@"; sleep 1; }
install() { sudo apt install -y "$@"; }
install_required() {
    local description="$1"
    shift

    if (( $# == 0 )); then
        msg_show "Skipping: $description (no packages specified)"
        return 0
    fi

    msg_show "$description"

    if ! install "$@"; then
        msg_show -e "Error during installation of: \n$*"
        return 1
    fi
}

install_essential() {
    install_required "Installing essential software: ${essential[*]}" \
        "${essential[@]}" || return 1

    msg_show "All essential software was successfully installed"
}

install_firmware() {
    install_required "Installing general firmware: ${general_firmware[*]}" \
        "${general_firmware[@]}" || return 1

    install_required "Installing network firmware: ${network_firmware[*]}" \
        "${network_firmware[@]}" || return 1

    if [ -f "/etc/network/interfaces" ]; then
        if ! sudo mv "/etc/network/interfaces" "/etc/network/interfaces.bak"; then
            msg_show "Failed to backup /etc/network/interfaces"
            return 1
        fi
    fi

    install_required "Installing graphics firmware: ${graphics_firmware[*]}" \
        "${graphics_firmware[@]}" || return 1

    msg_show "All firmware was successfully installed"
}
install_updates() {
    if [ -f "${TEMP_DIR}/up2date" ]; then
        msg_show "The computer is up to date. Continuing..."
        sed -i '/# BEGIN NOCTALIA INSTALLER/,/# END NOCTALIA INSTALLER/d' "$HOME/.bashrc"
        rm -f "${TEMP_DIR}/up2date"

    else
        

        if ! sudo apt update || ! sudo apt upgrade -y; then
            msg_show "Updates failed to complete, check your network settings"
            exit 1
        fi

        msg_show "Update completed successfully"
        
        install_firmware || exit 1
        install_essential || exit 1

        msg_show "The computer is going to be restarted to apply all updates and firmware"
        msg_show "The script gonna continue on your next login on bash"

        msg_show "Restaring in 5..."
        for i in {5..1}; do echo "$i..."; done


        if ! grep -Fq "# BEGIN NOCTALIA INSTALLER" "$HOME/.bashrc"; then
            cat >> "$HOME/.bashrc" <<EOF
# BEGIN NOCTALIA INSTALLER
if [[ -f "${TEMP_DIR}/up2date" ]]; then
    "$INSTALLER_PATH" --resume
fi
# END NOCTALIA INSTALLER
EOF
        fi

        if touch "${TEMP_DIR}/up2date"; then
            sudo reboot
            exit $?
        else
            msg_show "Could not create the update marker"
            exit 1
        fi
    fi
}
install_de_shell() {
    local SOURCE_FILE="/etc/apt/sources.list.d/noctalia-"
    local SF_CODENAME

    case "$DEBIAN_CODENAME" in
        forky|sid) SF_CODENAME="unstable.sources" ;;
        trixie)    SF_CODENAME="trixie.sources" ;;
        resolute)  SF_CODENAME="resolute.sources" ;;
        stonking)  SF_CODENAME="stonking.sources" ;;
        *)
            msg_show "Incompatible version: $DEBIAN_CODENAME"
            return 1
            ;;
    esac

    if [ ! -f "$SOURCE_FILE$SF_CODENAME" ]; then
        msg_show "No noctalia repo was found, adding the repo"

        msg_show "Getting noctalia repo keys"
        if ! wget -O "${TEMP_DIR}/nickh-archive-keyring.deb" \
            https://pkg.noctalia.dev/deb/nickh-archive-keyring.deb; then
            msg_show "Failed to download Noctalia repository keyring"
            return 1
        fi
        if ! sudo dpkg -i "${TEMP_DIR}/nickh-archive-keyring.deb"; then
            msg_show "Failed to install Noctalia repository keyring"
            return 1
        fi

        if ! wget -O "${TEMP_DIR}/noctalia-${SF_CODENAME}" \
            "https://pkg.noctalia.dev/deb/noctalia-$SF_CODENAME"; then
            msg_show "Failed to download Noctalia repository configuration"
            return 1
        fi
        if ! sudo mv "${TEMP_DIR}/noctalia-${SF_CODENAME}" "$SOURCE_FILE$SF_CODENAME"; then
            msg_show "Failed to install Noctalia repository configuration"
            return 1
        fi

        msg_show "Updating repos cache"
        if ! sudo apt update; then
            msg_show "Failed to update APT package lists after adding Noctalia repository"
            return 1
        fi
    fi

    install_required "Installing Boot Splash: ${boot_splash[*]}" \
        "${boot_splash[@]}" || return 1

    install_required "Installing Display manager: ${display_manager[*]}" \
        "${display_manager[@]}" || return 1

    msg_show "Allow the user to sync noctalia settings to greeter without password"
    noctalia-greeter passwordless-sync enable $USER

    install_required "Installing Window compositor: ${window_compositor[*]}" \
        "${window_compositor[@]}" || return 1

    install_required "Installing Desktop Shell: ${desktop_shell[*]}" \
        "${desktop_shell[@]}" || return 1

    msg_show "Installing Desktop Integrations"

    install_required "Security features: ${desktop_security_integration[*]}" \
        "${desktop_security_integration[@]}" || return 1

    install_required "Desktop portals: ${desktop_portal_integration[*]}" \
        "${desktop_portal_integration[@]}" || return 1

    install_required "GTK Platform: ${gtk_platform_integration[*]}" \
        "${gtk_platform_integration[@]}" --no-install-recommends || return 1

    install_required "QT Platform: ${qt6_platform_integration[*]}" \
        "${qt6_platform_integration[@]}" --no-install-recommends || return 1

    msg_show "Desktop Enviromment successfully installed"
}
configure_plymouth_theme() {
    if ! sudo plymouth-set-default-theme -R bgrt; then
        msg_show "Failed to configure Plymouth theme"
        return 1
    fi
}

install_appimage_launcher() {
    local APP_MANAGER_URL="https://github.com/kem-a/AppManager/releases/download/v3.8.0/AppManager-3.8.0-anylinux-${ARCH}.AppImage"
    
    msg_show "Downloading AppImage Manager"

    if wget -O "${TEMP_DIR}/AppManager-$ARCH.AppImage" "$APP_MANAGER_URL"; then
        if chmod +x "${TEMP_DIR}/AppManager-$ARCH.AppImage"; then
            msg_show "Installing AppImage Manager"
            if xvfb-run "${TEMP_DIR}/AppManager-$ARCH.AppImage" install "${TEMP_DIR}/AppManager-$ARCH.AppImage"; then
                msg_show "AppImage Manager installed successfully"
                HAS_APPIMAGE_MANAGER=true
            else msg_show "Error during installation of AppManager, check if the file is valid"; fi
        
        else msg_show "Could not make AppImage Manager executable"; fi
        
    else msg_show "Error during installation of AppManager, check if ${APP_MANAGER_URL} is reachable"; fi

    rm -f "${TEMP_DIR}/AppManager-$ARCH.AppImage"
}
install_appimages() {
    if [[ "$HAS_APPIMAGE_MANAGER" == true ]]; then
        local APP_MANAGER_BIN="app-manager"

        if ! command -v "$APP_MANAGER_BIN"; then
            APP_MANAGER_BIN="$HOME/Applications/AppManager";
        fi

        for url in "${appimages[@]}"; do
            if wget -O "${TEMP_DIR}/App.AppImage" "$url"; then
                xvfb-run $APP_MANAGER_BIN install "${TEMP_DIR}/App.AppImage"
                local INSTALL_STATUS=$?

                rm -rf "${TEMP_DIR}/App.AppImage"

                if (( INSTALL_STATUS == 0 )); then msg_show "AppImage $url successfully installed"

                else msg_show "Error during installation of ${url}, check if the file is valid"; fi
                
            else msg_show "Error during installation of url, check if ${url} is reachable"; fi
        done

    else msg_show "No AppImage Manager installed. skiping this part"; fi
}
install_flathub() {
    local FLATHUB_REMOTE="https://dl.flathub.org/repo/flathub.flatpakrepo"

    msg_show "Adding flathub to system"
    if ! sudo flatpak remote-add --if-not-exists --system flathub "$FLATHUB_REMOTE"; then
        msg_show "Error during Flathub addition"
        return 1
    fi

    msg_show "Flathub successfully added"
}
grub_boot_splash_update() {
    local GRUB_FILE="/etc/default/grub"
    local ALTERADO=false
    local PARAM

    if ! command -v "plymouth"; then
        msg_show "Plymoouth isn't installed, installing first to apply boot splash"
        install_required "Installing Boot Splash: ${boot_splash[*]}" \
            "${boot_splash[@]}" || return 1
            
        if ! configure_plymouth_theme; then exit 1; fi
    fi

    if ! grep -q '^GRUB_CMDLINE_LINUX_DEFAULT=' "$GRUB_FILE"; then
        msg_show "GRUB_CMDLINE_LINUX_DEFAULT was not found"
        return 1
    fi

    for PARAM in quiet splash; do
        if ! grep -Eq "^GRUB_CMDLINE_LINUX_DEFAULT=.*\b$PARAM\b" "$GRUB_FILE"; then
            if ! sudo sed -i "s/^\(GRUB_CMDLINE_LINUX_DEFAULT=\"[^\"]*\)\"/\1 $PARAM\"/" "$GRUB_FILE"; then
                msg_show "Failed to update GRUB parameter: $PARAM"
                return 1
            fi
            ALTERADO=true
        fi
    done

    if ! sudo sed -i 's/^GRUB_CMDLINE_LINUX_DEFAULT=" /GRUB_CMDLINE_LINUX_DEFAULT="/' "$GRUB_FILE"; then
        msg_show "Failed to normalize GRUB_CMDLINE_LINUX_DEFAULT"
        return 1
    fi

    if [[ "$ALTERADO" == true ]] && ! sudo update-grub; then
        msg_show "Failed to regenerate GRUB configuration"
        return 1
    fi
}
download_wallpapers() { # Not used all creadits to dharmx github repo
    local PREV_FOLDER=$(pwd)
    local WPPR_REPO="https://github.com/dharmx/walls.git"
    local WPPR_TEMP_FOLDER="${TEMP_DIR}/wallpaper"
    local WPPR_FOLDER="${HOME}/Pictures/Wallpapers"

    msg_show "Downloading nord wallpapers from dharmx git repo"

    if [ ! -d "$WPPR_TEMP_FOLDER" ]; then mkdir -p $WPPR_TEMP_FOLDER; fi
    if [ ! -d "$WPPR_FOLDER" ]; then mkdir -p $WPPR_FOLDER; fi

    git clone --depth 1 --filter=blob:none --sparse "${WPPR_REPO}" "${WPPR_TEMP_FOLDER}"

    cd "${WPPR_TEMP_FOLDER}"; git sparse-checkout set nord

    mv "${WPPR_TEMP_FOLDER}/nord" "${WPPR_FOLDER}"

    cd "${PREV_FOLDER}"

    msg_show "Wallpapers instaled on ${WPPR_FOLDER}"
}
install_default_de_configs() {
    msg_show "Installing default shell settings to home folder"

    if ! cp -a "${SCRIPT_DIR}/home_folder/." "${HOME}/"; then
        msg_show "Failed to copy default configurations"
        return 1
    fi

    msg_show "Adding fastfetch to run at tty login"
    echo "fastfetch" >> "$HOME/.bashrc"

    msg_show "Default configs set"
}


if [[ "${NOCTALIA_FUNCTIONS_ONLY:-false}" != true ]]; then
    msg_show "Debian noctalia shell DE installer"

    if [[ "$RESUME" != true ]]; then
        msg_show "Press enter to begin the installation" && read -r
    fi

    msg_show "At First: Installing Debian updates" && install_updates

    msg_show "Installing the desktop enviromment packages"
    msg_show "Installing desktop shell packages"
    if ! install_de_shell; then
        exit 1
    fi

    msg_show "Setting your BIOS logo as your boot splash"
    if ! configure_plymouth_theme; then exit 1; fi

    msg_show "Adding to GRUB the setting to enable boot splash on boot"
    if ! grub_boot_splash_update; then
        exit 1
    fi

    msg_show "Installing extra software managers"
    install "${software_managers[@]}"

    msg_show "Installing flathub" && install_flathub

    msg_show "Installing AppImage Manager" && install_appimage_launcher

    msg_show "Installing Software Stores: ${software_stores[*]}"
    install "${software_stores[@]}"

    msg_show "Installing extra softwares: ${software_extras[*]}"
    install "${software_extras[@]}"

    msg_show "Installing extra Flatpaks"
    flatpak install --noninteractive "${flatpaks[@]}"

    msg_show "Installing extra AppImages" && install_appimages

    msg_show "Installing extra softwares that came from custom scripts: ${installed_through_command[*]}"
    for command in "${installed_through_command[@]}"; do
        msg_show "Running command $command"
        bash -c "$command"
    done

    msg_show "Installing extras softwares/features from scripts folder"
    for script in "$SCRIPT_DIR"/extra_install_scripts/*; do
        [[ -f "$script" ]] || continue
        msg_show "Running script $script"
        "$script"
    done

    msg_show "Applying default configs to user session"
    if ! install_default_de_configs; then
        echo "Error while copyng the settins to the user folder"

        exit 1
    fi



    msg_show "The computer is going to be restarted to finish the installation"

    msg_show "Restaring in 5..."
    for i in {5..1}; do echo "$i..."; done

    msg_show "Cleaning temp folder and removing script auto boot"
    sed -i '/# BEGIN NOCTALIA INSTALLER/,/# END NOCTALIA INSTALLER/d' "$HOME/.bashrc"
    rm -rf "${TEMP_DIR}"

    sudo reboot
fi
