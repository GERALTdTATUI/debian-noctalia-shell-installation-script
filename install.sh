#!/bin/bash

ARCH=$(uname -m)
DEBIAN_CODENAME=$(. /etc/os-release && echo "$VERSION_CODENAME")
HAS_APPIMAGE_MANAGER=false
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
INSTALLER_PATH="$SCRIPT_DIR/install.sh"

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



mkdir -p "$SCRIPT_DIR/.tmp"
source "$SCRIPT_DIR/packages.list"

msg_show() { echo "$@"; sleep 1; }
install() { sudo apt install -y "$@"; }
install_required() {
    local description="$1"
    shift

    msg_show "$description"

    if ! install "$@"; then
        msg_show -e "Error during installation of: \n$*"
        return 1
    fi
}

install_essential() {
    install_required "Installing essential software: ${http_requesters[*]}" \
        "${http_requesters[@]}" || return 1

    msg_show "All essential software was successfully installed"
}

install_firmware() {
    install_required "Installing general firmware: ${general_firmware[*]}" \
        "${general_firmware[@]}" || return 1

    install_required "Installing network firmware: ${network_firmware[*]}" \
        "${network_firmware[@]}" || return 1

    install_required "Installing graphics firmware: ${graphics_firmware[*]}" \
        "${graphics_firmware[@]}" || return 1

    msg_show "All firmware was successfully installed"
}
install_updates() {
    if [ -f "$SCRIPT_DIR/.tmp/up2date" ]; then
        msg_show "The computer is up to date. Continuing..."
        sed -i '/# BEGIN NOCTALIA INSTALLER/,/# END NOCTALIA INSTALLER/d' "$HOME/.bashrc"
        rm -f "$SCRIPT_DIR/.tmp/up2date"

    else
        sudo apt update && sudo apt upgrade -y

        if [ ! $? -eq 0 ]; then
            msg_show "Updates failed to complete, check your network settings"

            exit 1
        fi

        msg_show "Update completed successfully"
        
        install_firmware || exit 1
        install_essential || exit 1

        msg_show "The computer is going to be restarted to apply all updates and firmware"
        msg_show "The script gonna continue on your next login on bash"

        msg_show "Restaring in 5..."
        for i in {5..1}; do msg_show "$i..."; done


        if ! grep -Fq "# BEGIN NOCTALIA INSTALLER" "$HOME/.bashrc"; then
            cat >> "$HOME/.bashrc" <<EOF
# BEGIN NOCTALIA INSTALLER
if [[ -f "$SCRIPT_DIR/.tmp/up2date" ]]; then
    "$INSTALLER_PATH" --resume
fi
# END NOCTALIA INSTALLER
EOF
        fi

        if touch "$SCRIPT_DIR/.tmp/up2date"; then
            sudo reboot
            exit $?
        else
            msg_show -e "Could not create the update marker"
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
        if ! wget -O "$SCRIPT_DIR/.tmp/nickh-archive-keyring.deb" \
            https://pkg.noctalia.dev/deb/nickh-archive-keyring.deb; then
            msg_show -e "Failed to download Noctalia repository keyring"
            return 1
        fi
        if ! sudo dpkg -i "$SCRIPT_DIR/.tmp/nickh-archive-keyring.deb"; then
            msg_show -e "Failed to install Noctalia repository keyring"
            return 1
        fi

        msg_show "Installing noctalia repo"
        if ! sudo wget -O "$SOURCE_FILE$SF_CODENAME" \
            "https://pkg.noctalia.dev/deb/noctalia-$SF_CODENAME"; then
            msg_show -e "Failed to download Noctalia repository configuration"
            return 1
        fi

        msg_show "Updating repos cache"
        if ! sudo apt update; then
            msg_show -e "Failed to update APT package lists after adding Noctalia repository"
            return 1
        fi
    fi

    install_required "Installing Display manager: ${display_manager[*]}" \
        "${display_manager[@]}" || return 1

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
install_appimage_launcher() {
    local APP_MANAGER_URL="https://github.com/kem-a/AppManager/releases/download/v3.8.0/AppManager-3.8.0-anylinux-${ARCH}.AppImage"
    msg_show "Downloading AppImage Manager"
    wget -O "$SCRIPT_DIR/.tmp/AppManager-$ARCH.AppImage" "$APP_MANAGER_URL"

    if [ $? -eq 0 ]; then
        if chmod +x "$SCRIPT_DIR/.tmp/AppManager-$ARCH.AppImage"; then
            msg_show "Installing AppImage Manager"
            "$SCRIPT_DIR/.tmp/AppManager-$ARCH.AppImage" install "$SCRIPT_DIR/.tmp/AppManager-$ARCH.AppImage"
            if [ $? -eq 0 ]; then
                msg_show "AppImage Manager installed successfully"
                HAS_APPIMAGE_MANAGER=true
            else msg_show -e "Error during installation of AppManager, check if the file is valid"; fi
        
        else msg_show -e "Could not make AppImage Manager executable"; fi
        
    else msg_show -e "Error during installation of AppManager, check if ${APP_MANAGER_URL} is reachable"; fi
}
install_appimages() {
    if [[ "$HAS_APPIMAGE_MANAGER" == true ]]; then
        for url in "${appimages[@]}"; do
            wget -O "$SCRIPT_DIR/.tmp/App.AppImage" "$url"
            if [ $? -eq 0 ]; then
                app-manager install "$SCRIPT_DIR/.tmp/App.AppImage"
                if [ $? -eq 0 ]; then
                    msg_show "AppImage $url successfully installed"

                    rm -rf "$SCRIPT_DIR/.tmp/App.AppImage"

                else msg_show -e "Error during installation of url, check if the file is valid"; fi
                
            else msg_show -e "Error during installation of url, check if ${url} is reachable"; fi
        done

    else msg_show "No AppImage Manager installed. skiping this part"; fi
}
install_flathub() {
    local FLATHUB_REMOTE="https://dl.flathub.org/repo/flathub.flatpakrepo"

    msg_show "Adding flathub to system"
    if ! sudo flatpak remote-add --if-not-exists --system flathub "$FLATHUB_REMOTE"; then
        msg_show "Erro during flathub addition, check if the repo is still reachable"
    fi
}
grub_boot_splash_update() {
    local GRUB_FILE="/etc/default/grub"
    local ALTERADO=false
    local PARAM

    for PARAM in quiet splash; do
        if ! grep -Eq "^GRUB_CMDLINE_LINUX_DEFAULT=.*\b$PARAM\b" "$GRUB_FILE"; then
            if ! sudo sed -i "s/^\(GRUB_CMDLINE_LINUX_DEFAULT=\"[^\"]*\)\"/\1 $PARAM\"/" "$GRUB_FILE"; then
                msg_show -e "Failed to update GRUB parameter: $PARAM"
                return 1
            fi
            ALTERADO=true
        fi
    done

    if ! sudo sed -i 's/^GRUB_CMDLINE_LINUX_DEFAULT=" /GRUB_CMDLINE_LINUX_DEFAULT="/' "$GRUB_FILE"; then
        msg_show -e "Failed to normalize GRUB_CMDLINE_LINUX_DEFAULT"
        return 1
    fi

    if [[ "$ALTERADO" == true ]] && ! sudo update-grub; then
        msg_show -e "Failed to regenerate GRUB configuration"
        return 1
    fi
}



msg_show "Debian noctalia shell DE installer"

if [[ "$RESUME" != true ]]; then
    msg_show "Press enter to begin the installation" && read -r
fi

msg_show "At First: Installing Debian updates" && install_updates

msg_show "Installing the desktop enviromment packages"

msg_show "Boot splash install"
install "${boot_splash[@]}";  if [ ! $? -eq 0 ]; then msg_show -e "Error during installation of: \n${boot_splash[*]}"; exit 1; fi

msg_show "Setting your bios logo as your boot splash"
sudo plymouth-set-default-theme bgrt

msg_show "Adding to GRUB the setting to enable boot splash on boot"
if ! grub_boot_splash_update; then
    exit 1
fi

msg_show "Installing desktop shell packages"
if ! install_de_shell; then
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

