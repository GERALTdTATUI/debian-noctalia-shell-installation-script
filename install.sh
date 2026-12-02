#!/bin/bash

ARCH=$(uname -m)
DEBIAN_CODENAME=$(. /etc/os-release && echo "$VERSION_CODENAME")
HAS_APPIMAGE_MANAGER=false
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
INSTALLER_PATH="$SCRIPT_DIR/install.sh"



source $SCRIPT_DIR/packages.list

msg_show() { echo "$@"; sleep 1; }
install() { sudo apt install -y "$@"; }

install_essential() {
    msg_show "Installing some essential softwares to request third party packages"

    install $http_requesters;  if [ ! $? -eq 0 ]; then msg_show -e "Error during installation of: \n$http_requesters"; exit 1; fi

    msg_show "All softwares was successfully installed"
}
install_firmware() {
    msg_show "Installing some common needed firmwares"

    install $general_firmware;  if [ ! $? -eq 0 ]; then msg_show -e "Error during installation of: \n$general_firmware"; exit 1; fi
    install $network_firmware;  if [ ! $? -eq 0 ]; then msg_show -e "Error during installation of: \n$network_firmware"; exit 1; fi
    install $graphics_firmware; if [ ! $? -eq 0 ]; then msg_show -e "Error during installation of: \n$graphics_firmware"; exit 1; fi

    msg_show "All firmwares were successfully installed"
}
install_updates() {
    if [ -f "$SCRIPT_DIR/.tmp/up2date" ]; then
        msg_show "The computer is up to date. Continuing..."
        sed -i '/# BEGIN NOCTALIA INSTALLER/,/# END NOCTALIA INSTALLER/d' "$HOME/.bashrc"

    else
        sudo apt update && sudo apt upgrade -y

        if [ ! $? -eq 0 ]; then
            msg_show "Updates failed to complete, check your network settings"

            exit 1
        fi

        msg_show "Update completed successfully" && install_firmware && install_essential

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

        touch $SCRIPT_DIR/.tmp/up2date && sudo reboot && exit 1
    fi
}
install_de_shell() {
    SOURCE_FILE="/etc/apt/sources.list.d/noctalia-"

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
        wget https://pkg.noctalia.dev/deb/nickh-archive-keyring.deb && sudo dpkg -i nickh-archive-keyring.deb

        msg_show "Installing noctalia repo"
        sudo wget -O "$SOURCE_FILE$SF_CODENAME" https://pkg.noctalia.dev/deb/noctalia-$SF_CODENAME

        msg_show "Updating repos cache" 
        sudo apt update
    fi        

    msg_show "Installing Display manager: $display_manager" && install $display_manager;  
    if [ ! $? -eq 0 ]; then msg_show -e "Error during installation of: \n$display_manager"; exit 1; fi
    
    msg_show "Installing Window compositor: $window_compositor" && install $window_compositor;  
    if [ ! $? -eq 0 ]; then msg_show -e "Error during installation of: \n$window_compositor"; exit 1; fi
    
    msg_show "Installing Desktop Shell: $desktop_shell" && install $desktop_shell;  
    if [ ! $? -eq 0 ]; then msg_show -e "Error during installation of: \n$desktop_shell"; exit 1; fi
    
    
    msg_show "Installing Desktop Integrations"
    msg_show "Security features" && install $desktop_security_integration;  
    if [ ! $? -eq 0 ]; then msg_show -e "Error during installation of: \n$desktop_security_integration"; exit 1; fi
    msg_show "Desktop portals" && install $desktop_portal_integration;  
    if [ ! $? -eq 0 ]; then msg_show -e "Error during installation of: \n$desktop_portal_integration"; exit 1; fi
    msg_show "GTK Platform" && install $gtk_platform_integration --no-install-recommends;  
    if [ ! $? -eq 0 ]; then msg_show -e "Error during installation of: \n$gtk_platform_integration"; exit 1; fi
    msg_show "QT Platform" && install $qt6_platform_integration --no-install-recommends;  
    if [ ! $? -eq 0 ]; then msg_show -e "Error during installation of: \n$qt6_platform_integration"; exit 1; fi

    msg_show "Desktop Enviromment successfully installed"
}
install_appimage_launcher() {
    msg_show "Downloading AppImage Manager"
    wget -O "$SCRIPT_DIR/.tmp/AppManager-$ARCH.AppImage" \
        https://github.com/kem-a/AppManager/releases/download/v3.8.0/AppManager-3.8.0-anylinux-$ARCH.AppImage

    if [ $? -eq 0 ]; then
        chmod +x $SCRIPT_DIR/.tmp/AppManager-$ARCH.AppImage

        echo "Installing AppImage Manager"
        "$SCRIPT_DIR/.tmp/AppManager-$ARCH.AppImage" install $SCRIPT_DIR/.tmp/AppManager-$ARCH.AppImage
        if [ $? -eq 0 ]; then
            msg_show "AppImage Manager installed successfully"
            HAS_APPIMAGE_MANAGER=true

        else msg_show -e "Error during installation of AppManager, check if the file is valid"; fi
        
    else msg_show -e "Error during installation of AppManager, check if the link is reachable"; fi
}
install_appimages() {
    if [ $HAS_APPIMAGE_MANAGER == true ]; then
        for url in $appimages; do
            wget -O $SCRIPT_DIR/.tmp/App.AppImage $url
            if [ $? -eq 0 ]; then
                app-manager install $SCRIPT_DIR/.tmp/App.AppImage
                if [ $? -eq 0 ]; then
                    msg_show "AppImage $url successfully installed"

                    rm -rf $SCRIPT_DIR/.tmp/App.AppImage

                else msg_show -e "Error during installation of url, check if the file is valid"; fi
                
            else msg_show -e "Error during installation of url, check if the link is reachable"; fi
        done

    else msg_show "No AppImage Manager installed. skiping this part"; fi
}
install_flathub() {
    msg_show "Adding flathub to system"
    sudo flatpak remote-add --if-not-exists --system flathub https://dl.flathub.org/repo/flathub.flatpakrepo
}
grub_boot_splash_update() {
    GRUB_FILE="/etc/default/grub"
    ALTERADO=false

    for PARAM in quiet splash; do
        if ! grep -Eq "^GRUB_CMDLINE_LINUX_DEFAULT=.*\b$PARAM\b" "$GRUB_FILE"; then
            sudo sed -i "s/^\(GRUB_CMDLINE_LINUX_DEFAULT=\"[^\"]*\)\"/\1 $PARAM\"/" "$GRUB_FILE"
            ALTERADO=true
        fi
    done

    sudo sed -i 's/^GRUB_CMDLINE_LINUX_DEFAULT=" /GRUB_CMDLINE_LINUX_DEFAULT="/' "$GRUB_FILE"

    if [ "$ALTERADO" = true ]; then
        sudo update-grub
    fi
}

mkdir -p $SCRIPT_DIR/$SCRIPT_DIR/.tmp


msg_show "Debian noctalia shell DE installer"

msg_show "Press enter to begin the installation" && read

msg_show "At First: Installing Debian updates" && install_updates

msg_show "Installing the desktop enviromment packages"

msg_show "Boot splash install"
install $boot_splash;  if [ ! $? -eq 0 ]; then msg_show -e "Error during installation of: \n$boot_splash"; exit 1; fi

msg_show "Setting your bios logo as your boot splash"
sudo plymouth-set-default-theme bgrt

msg_show "Adding to GRUB the setting to enable boot splash on boot" && grub_boot_splash_update

msg_show "Installing desktop shell packages" && install_de_shell

msg_show "Installing extra software managers"
install $software_managers

msg_show "Installing flathub" && install_flathub

msg_show "Installing AppImage Manager" && install_appimage_launcher

msg_show "Installing Software Stores: $software_stores"
install $software_stores

msg_show "Installing extra softwares: $software_extras"
install $software_extras

msg_show "Installing extra Flatpaks"
flatpak install --noninteractive $flatpaks

msg_show "Installing extra AppImages" && install_appimages

msg_show "Installing extra softwares that came from custom scripts: $installed_through_command"
for command in "${installed_through_command[@]}"; do
    msg_show "Running command $command"
    bash -c "$command"
done

msg_show "Installing extras softwares/features from scripts folder"
for script in ./extra_install_scripts/*; do
    msg_show "Running script $script"
    ./"$script"
done

