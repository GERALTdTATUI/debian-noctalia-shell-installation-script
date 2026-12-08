#!/usr/bin/env bash
# Noctalia + Umbriel installer for Debian Forky/Sid and Ubuntu 26.04/26.10.
# Built-in Debian and Ubuntu package lists are embedded; an optional external list can override them.

set -Eeuo pipefail
IFS=$'\n\t'

PACKAGE_FILE=""
CLI_PROFILE="menu"
INTERACTIVE=0
HOME_CONFIG_LEVEL="all"
HOME_CONFIG_EXPLICIT=0
FLATPAK_THEME_ACCESS="yes"
FLATPAK_THEME_ACCESS_EXPLICIT=0
WALLPAPERS_ENABLED="yes"
WALLPAPERS_EXPLICIT=0
REBOOT_REQUESTED=0
REBOOT_DISABLED=0
declare -A GROUP_ENABLED=()
declare -A GROUP_CLI_OVERRIDDEN=()

# ---------- Colors and reporting ----------
if [[ -t 1 ]]; then
    RED=$'\033[0;31m'; GREEN=$'\033[0;32m'; YELLOW=$'\033[0;33m'
    BLUE=$'\033[0;34m'; CYAN=$'\033[0;36m'; BOLD=$'\033[1m'; RESET=$'\033[0m'
else
    RED=''; GREEN=''; YELLOW=''; BLUE=''; CYAN=''; BOLD=''; RESET=''
fi

SUCCESS_ITEMS=()
FAILED_ITEMS=()
SKIPPED_ITEMS=()
APT_UPDATE_ATTEMPTED=0
APT_UPDATE_OK=0
PLYMOUTH_INSTALL_REQUESTED=0
INSTALL_PROFILE=""

info()    { printf '%s[INFO]%s %s\n' "$BLUE" "$RESET" "$*"; }
success() { printf '%s[ OK ]%s %s\n' "$GREEN" "$RESET" "$*"; }
warn()    { printf '%s[WARN]%s %s\n' "$YELLOW" "$RESET" "$*"; }
error()   { printf '%s[FAIL]%s %s\n' "$RED" "$RESET" "$*" >&2; }
section() { printf '\n%s== %s ==%s\n' "$BOLD$CYAN" "$*" "$RESET"; }

record_success() { SUCCESS_ITEMS+=("$1"); }
record_failure() { FAILED_ITEMS+=("$1"); }
record_skip()    { SKIPPED_ITEMS+=("$1"); }

show_help() {
    cat <<'EOF'
Usage: install.sh [PROFILE] [OPTIONS] [PACKAGE_FILE]

Profiles (automatic by default):
  --menu, --main-menu    Show the interactive profile menu (default)
  --desktop              Install the Desktop profile: for systems that already
                         have a desktop environment (GNOME, XFCE, KDE, etc.);
                         installs the Noctalia core plus extra applications
                         such as browsers, media players and other software.
  --minimal              Install the Minimal profile: also for systems that
                         already have a desktop environment; installs only
                         the Noctalia core, without extra applications.
  --complete             Install the Complete profile: intended for systems
                         without a graphical interface, especially headless
                         Debian installations; installs the full desktop stack.
  --manual               Install all sections automatically, like --complete,
                         unless --interactive is also specified.
  --install-desktop      Alias for --desktop
  --install-minimal      Alias for --minimal
  --install-complete     Alias for --complete
  --install-manual       Alias for --manual

Interaction:
  --interactive          Ignore all other installation/group/customization
                         switches and ask the user for every choice. A profile
                         selector (for example --complete) still selects the
                         profile whose questions will be presented.
                         With --manual, this opens the manual section/package picker.

Application groups (use --with-GROUP or --without-GROUP):
  window-compositor, desktop-shell, desktop-portal, general-firmware,
  network-firmware, graphics-firmware, boot-splash, display-manager,
  security-integration, gtk-integration, qt-integration,
  software-managers, software-stores, software-extras,
  software-extras-no-recommends, flatpaks, appimages, extra-applications,
  nautilus-extensions, debian-extras

Customizations:
  --home-config=all|umbriel|none
  --wallpapers / --no-wallpapers
  --flatpak-theme-access / --no-flatpak-theme-access
  --reboot / --no-reboot
                         Reboot is enabled by default after installation;
                         --no-reboot disables it. In interactive mode, the
                         final reboot prompt defaults to Yes.
  --help

An optional external Bash package-list file may be supplied as a positional argument.
EOF
}

parse_arguments() {
    local arg group value
    while (($#)); do
        arg="$1"
        case "$arg" in
            --menu|--main-menu) CLI_PROFILE=menu ;;
            --desktop|--install-desktop) CLI_PROFILE=desktop ;;
            --minimal|--install-minimal) CLI_PROFILE=minimal ;;
            --complete|--install-complete) CLI_PROFILE=complete ;;
            --manual|--install-manual) CLI_PROFILE=manual ;;
            --interactive) INTERACTIVE=1 ;;
            --home-config=*)
                HOME_CONFIG_LEVEL="${arg#*=}"
                HOME_CONFIG_EXPLICIT=1
                [[ "$HOME_CONFIG_LEVEL" =~ ^(all|umbriel|none)$ ]] || { error "Invalid --home-config value: $HOME_CONFIG_LEVEL"; exit 2; }
                ;;
            --wallpapers) WALLPAPERS_ENABLED=yes; WALLPAPERS_EXPLICIT=1 ;;
            --no-wallpapers) WALLPAPERS_ENABLED=no; WALLPAPERS_EXPLICIT=1 ;;
            --flatpak-theme-access) FLATPAK_THEME_ACCESS=yes; FLATPAK_THEME_ACCESS_EXPLICIT=1 ;;
            --no-flatpak-theme-access) FLATPAK_THEME_ACCESS=no; FLATPAK_THEME_ACCESS_EXPLICIT=1 ;;
            --reboot) REBOOT_REQUESTED=1 ;;
            --no-reboot) REBOOT_DISABLED=1 ;;
            --with-*|--without-*)
                if [[ "$arg" == --with-* ]]; then group="${arg#--with-}"; value=yes
                else group="${arg#--without-}"; value=no; fi
                case "$group" in
                    window-compositor|desktop-shell|desktop-portal|general-firmware|network-firmware|graphics-firmware|boot-splash|display-manager|security-integration|gtk-integration|qt-integration|software-managers|software-stores|software-extras|software-extras-no-recommends|flatpaks|appimages|extra-applications|nautilus-extensions|debian-extras)
                        GROUP_ENABLED["$group"]="$value"
                        GROUP_CLI_OVERRIDDEN["$group"]=1
                        ;;
                    *) error "Unknown application group: $group"; exit 2 ;;
                esac
                ;;
            --help|-h) show_help; exit 0 ;;
            --*) error "Unknown option: $arg"; show_help >&2; exit 2 ;;
            *)
                if [[ -z "$PACKAGE_FILE" ]]; then PACKAGE_FILE="$arg"
                else error "Unexpected extra argument: $arg"; exit 2; fi
                ;;
        esac
        shift
    done
}

parse_arguments "$@"
if [[ "$CLI_PROFILE" == menu ]]; then INTERACTIVE=1; fi

# --interactive deliberately takes precedence over every other installation
# and customization switch. The profile selector is retained, but all group
# and customization choices are asked again during the installation.
if (( INTERACTIVE )); then
    GROUP_ENABLED=()
    GROUP_CLI_OVERRIDDEN=()
    HOME_CONFIG_LEVEL=all
    HOME_CONFIG_EXPLICIT=0
    FLATPAK_THEME_ACCESS=yes
    FLATPAK_THEME_ACCESS_EXPLICIT=0
    WALLPAPERS_ENABLED=yes
    WALLPAPERS_EXPLICIT=0
    REBOOT_REQUESTED=0
    REBOOT_DISABLED=0
fi
for group in window-compositor desktop-shell desktop-portal general-firmware network-firmware graphics-firmware boot-splash display-manager security-integration gtk-integration qt-integration software-managers software-stores software-extras software-extras-no-recommends flatpaks appimages extra-applications nautilus-extensions debian-extras; do
    : "${GROUP_ENABLED[$group]:=yes}"
done

on_error() {
    local rc=$?
    error "Unexpected error on line ${BASH_LINENO[0]:-unknown} (exit status $rc). Continuing where safe."
    return 0
}
trap on_error ERR

# ---------- Privileges and operating-system detection ----------
if (( EUID != 0 )); then
    command -v sudo >/dev/null 2>&1 || { error "sudo is required. Install sudo or run this script as root."; exit 1; }
    sudo -v || { error "Unable to obtain administrative privileges."; exit 1; }
    # Re-exec as root so every privileged operation has consistent permissions.
    # SUDO_USER is retained and used for user-scoped commands and AppImages.
    exec sudo -E -- "$BASH" "$0" "$@"
fi
TARGET_USER="${SUDO_USER:-root}"

if [[ "$TARGET_USER" == root ]]; then
    TARGET_HOME="/root"
else
    TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"
    [[ -n "$TARGET_HOME" && -d "$TARGET_HOME" ]] || { error "Could not determine the home directory for $TARGET_USER."; exit 1; }
fi

[[ -r /etc/os-release ]] || { error "/etc/os-release is missing or unreadable."; exit 1; }
# shellcheck disable=SC1091
. /etc/os-release
OS_ID="${ID:-unknown}"
OS_NAME="${PRETTY_NAME:-${NAME:-$OS_ID}}"
OS_VERSION="${VERSION_ID:-unknown}"
OS_CODENAME="${VERSION_CODENAME:-${UBUNTU_CODENAME:-unknown}}"
COMPATIBLE=0
NOCTALIA_SOURCE=""

case "$OS_ID:$OS_CODENAME:$OS_VERSION" in
    debian:forky:*|debian:sid:*) COMPATIBLE=1; NOCTALIA_SOURCE="noctalia-unstable.sources" ;;
    ubuntu:*:26.04|ubuntu:resolute:*) COMPATIBLE=1; NOCTALIA_SOURCE="noctalia-resolute.sources" ;;
    ubuntu:*:26.10|ubuntu:stonking:*) COMPATIBLE=1; NOCTALIA_SOURCE="noctalia-stonking.sources" ;;
esac

printf '\n%s%sNoctalia + Umbriel Installation%s\n' "$BOLD" "$CYAN" "$RESET"
printf 'Detected system: %s (%s; codename: %s)\n' "$OS_NAME" "$OS_VERSION" "$OS_CODENAME"
if (( COMPATIBLE )); then
    printf '%s[COMPATIBLE]%s Supported target detected.\n' "$GREEN" "$RESET"
else
    printf '%s[UNSUPPORTED / WARNING]%s This system is not in the supported target list.\n' "$YELLOW" "$RESET"
    read -r -p "Continue anyway? [y/N] " answer
    [[ "$answer" =~ ^[Yy]$ ]] || exit 0
    warn "Continuing on an unsupported distribution. Package names and repository compatibility are not guaranteed."
fi

# ---------- Built-in package lists ----------
# The installer is self-contained. These lists are embedded defaults, so no
# companion package file is required. A trusted external Bash package list can
# optionally be supplied as the first argument to override the built-in list.
load_builtin_packages() {
    case "$OS_ID" in
        debian)
            # 0. Essential
            essential=(
                wget
                curl
                git
                gpg
                rsync
                xvfb
            )

            general_firmware=(
                # firmware-linux #Only use if needed
                # firmware-linux-nonfree #Only use if needed
            )

            network_firmware=(
                network-manager
                bluetooth
                rfkill
                # blueman
                bluez
                bluez-tools
            )

            graphics_firmware=(
                libglx-mesa0
                libegl-mesa0
                libgbm1
                mesa-vulkan-drivers
                mesa-va-drivers
                mesa-vdpau-drivers
                libegl1
            )

            # 1. Essential shell packs
            boot_splash=(
                plymouth
                plymouth-themes
            )

            display_manager=(
                noctalia-greeter # Requires the official Noctalia repository
            )

            window_compositor=(
                umbriel # Requires the official Noctalia repository
            )

            desktop_shell=(
                noctalia # Requires the official Noctalia repository
            )

            # 2. Desktop integrations
            desktop_security_integration=(
                pkexec # needed to enable noctalia greeter theme auto sync
                polkitd
                gnome-keyring
            )

            desktop_portal_integration=(
                xdg-desktop-portal
                xdg-desktop-portal-gtk
                xdg-desktop-portal-umbriel # Requires the official Noctalia repository
            )

            gtk_platform_integration=(
                libgtk-3-0
                libgtk-4-1
                adwaita-icon-theme
                adwaita-icon-theme-legacy
            )

            qt6_platform_integration=(
                plasma-integration
                qt6-gtk-platformtheme
                qtwayland5
                qt6-wayland
                adwaita-qt
                adwaita-qt6
            )

            software_managers=(
                flatpak
                fuse
                fuse3
                # snap # pure trash, but you can install it if you want
            )

            software_stores=(
                plasma-discover
                plasma-discover-backend-flatpak
                # gnome-software # I reckon is the most beatiful, but discover is faster to me
                # bazaar # Best one I've ever used, but discover serves its porpuse with plus'es
            )

            software_extras=(
                alacritty
                luciole # Requires the official Noctalia repository
                file-roller
                resources
                bat
                eza
                sshfs
                fastfetch
                htop
                iperf3
                docker.io
                docker-compose
                gnome-boxes
                gnome-disk-utility
                timeshift
                wayland-protocols
                7zip
                # baobab
                # codium # installed via extra-scripts
                distrobox
                exfatprogs
                ffmpeg
                gamemode
                gnome-text-editor
                xz-utils
                xfsprogs
                xdg-utils
                unrar
                unzip
                ttf-mscorefonts-installer
                traceroute
                showtime
                seahorse
                remmina
                ntfs-3g
                # nextcloud-iffice-nextcloudoffice #installed via extra-scripts
            )

            software_extras_without_recommends=(
                # nautilus
                # nautilus-share
                # nautilus-admin
                # nautilus-image-converter
                # nautilus-extension-any-terminal # installed via extra script
                # nautilus-my-computer
            )

            flatpaks=(
                app.zen_browser.zen
                org.chromium.Chromium
                com.discordapp.Discord
                com.github.tchx84.Flatseal
                com.github.wwmm.easyeffects
                com.heroicgameslauncher.hgl
                com.moonlight_stream.Moonlight
                com.ranfdev.DistroShelf
                com.rtosta.zapzap
                com.unicornsonlsd.finamp
                com.vysp3r.ProtonPlus
                dev.geopjr.Collision
                io.anytype.anytype
                io.github.radiolamp.mangojuice
                org.angryip.ipscan
                org.gnome.Decibels
                org.gnome.Snapshot
                org.localsend.localsend_app
                org.pipewire.Helvum
                org.pvermeer.WebAppHub
                org.qbittorrent.qBittorrent
            )

            appimages=(
                # "https://gitlab.com/api/v4/projects/89111481/packages/generic/freegosy/0.6.1-nightly-65-g01982da/Freegosy-0.6.1-nightly-65-linux-x86_64.AppImage"
            )

            # Optional extra installers. These are available in Complete Install
            # and as individually selectable sections in Manual Install.
            extra_applications=(umbrielmod nextcloud-office steam vscodium)
            nautilus_extensions=(nautilus-any-terminal nautilus-collision-extension)
            debian_only_extras=(libfuse2t64)
            ;;
        ubuntu)
            essential=(
                wget
                curl
                git
                gpg
                rsync
                xvfb
            )

            general_firmware=(
                # linux-firmware # Equivalent to firmware-linux and non-free firmware on Debian
            )

            network_firmware=(
                network-manager
                bluetooth
                rfkill
                # blueman
                bluez
                bluez-tools
            )

            graphics_firmware=(
                libglx-mesa0
                libegl-mesa0
                libgbm1
                mesa-vulkan-drivers
                mesa-libgallium # Replaces mesa-va-drivers and mesa-vdpau-drivers
                libegl1
            )

            # 1. Essential shell packs
            boot_splash=(
                plymouth
                plymouth-themes
            )

            display_manager=(
                noctalia-greeter # Provided by the official Noctalia repository
            )

            window_compositor=(
                umbriel # Provided by the official Noctalia repository
            )

            desktop_shell=(
                noctalia # Provided by the official Noctalia repository
            )

            # 2. Desktop integrations
            desktop_security_integration=(
                pkexec # needed to enable noctalia greeter theme auto sync
                polkitd
                gnome-keyring
            )

            desktop_portal_integration=(
                xdg-desktop-portal
                xdg-desktop-portal-gtk
                xdg-desktop-portal-umbriel # Provided by the official Noctalia repository
            )

            gtk_platform_integration=(
                libgtk-3-0t64 # Renamed in Ubuntu (64-bit time_t transition)
                libgtk-4-1
                adwaita-icon-theme
                adwaita-icon-theme-legacy
            )

            qt6_platform_integration=(
                plasma-integration
                qt6-gtk-platformtheme
                qtwayland5
                qt6-wayland
                adwaita-qt
                adwaita-qt6
            )

            software_managers=(
                flatpak
                fuse3
                libfuse2t64 # Replaces the old 'fuse' package for AppImage support
                # snap
            )

            software_stores=(
                plasma-discover
                plasma-discover-backend-flatpak
                # gnome-software
            )

            software_extras=(
                alacritty
                luciole # Provided by the official Noctalia repository
                file-roller
                resources # Available in the 'main' repository since 26.04
                bat
                eza
                sshfs
                fastfetch
                htop
                iperf3
                docker.io
                docker-compose-v2 # Replaces the old docker-compose package
                gnome-boxes
                gnome-disk-utility
                timeshift
                wayland-protocols
                7zip
                # baobab
                # codium
                distrobox
                exfatprogs
                ffmpeg
                gamemode
                gnome-text-editor
                xz-utils
                xfsprogs
                xdg-utils
                unrar # Requires the 'multiverse' repository component
                unzip
                ttf-mscorefonts-installer # Requires the 'multiverse' repository component
                traceroute
                showtime # Available in the 'main' repository since 26.04
                seahorse
                remmina
                ntfs-3g
            )

            software_extras_without_recommends=(
                # nautilus
                # nautilus-share
                # nautilus-admin
                # nautilus-image-converter
                # nautilus-extension-any-terminal # installed via extra script
                # nautilus-my-computer
            )

            flatpaks=(
                app.zen_browser.zen
                org.chromium.Chromium
                com.discordapp.Discord
                com.github.tchx84.Flatseal
                com.github.wwmm.easyeffects
                com.heroicgameslauncher.hgl
                com.moonlight_stream.Moonlight
                com.ranfdev.DistroShelf
                com.rtosta.zapzap
                com.unicornsonlsd.finamp
                com.vysp3r.ProtonPlus
                dev.geopjr.Collision
                io.anytype.anytype
                io.github.radiolamp.mangojuice
                org.angryip.ipscan
                org.gnome.Decibels
                org.gnome.Snapshot
                org.localsend.localsend_app
                org.pipewire.Helvum
                org.pvermeer.WebAppHub
                org.qbittorrent.qBittorrent
            )

            appimages=(
                # "https://gitlab.com/api/v4/projects/89111481/packages/generic/freegosy/0.6.1-nightly-65-g01982da/Freegosy-0.6.1-nightly-65-linux-x86_64.AppImage"
            )

            # Optional extra installers. These are available in Complete Install
            # and as individually selectable sections in Manual Install.
            extra_applications=(umbrielmod nextcloud-office steam vscodium)
            nautilus_extensions=(nautilus-any-terminal nautilus-collision-extension)
            debian_only_extras=()
            ;;
        *)
            error "No built-in package list is defined for $OS_ID. Supply a package-list file as an argument."
            return 1
            ;;
    esac
}

if [[ -n "${PACKAGE_FILE:-}" ]]; then
    [[ "$PACKAGE_FILE" == /* ]] || PACKAGE_FILE="$PWD/$PACKAGE_FILE"
    [[ -f "$PACKAGE_FILE" && -r "$PACKAGE_FILE" ]] || { error "Package list not found or unreadable: $PACKAGE_FILE"; exit 1; }
    warn "Importing external package list: $PACKAGE_FILE"
    info "External package lists are trusted Bash code and will be sourced."
    # shellcheck disable=SC1090
    source "$PACKAGE_FILE"
else
    info "Using the built-in $OS_ID package list. No external package file is required."
    load_builtin_packages || exit 1
fi

# Ensure every expected array exists, even if an optional custom list omits it.
ARRAY_NAMES=(essential general_firmware network_firmware graphics_firmware boot_splash display_manager window_compositor desktop_shell desktop_security_integration desktop_portal_integration gtk_platform_integration qt6_platform_integration software_managers software_stores software_extras software_extras_without_recommends flatpaks appimages extra_applications nautilus_extensions debian_only_extras)
for name in "${ARRAY_NAMES[@]}"; do
    declare -p "$name" >/dev/null 2>&1 || declare -ga "$name=()"
done
# Keep the additional installer entries available when an older external
# package list is supplied and does not yet define these newer arrays.
if [[ -n "${PACKAGE_FILE:-}" ]]; then
    declare -p extra_applications >/dev/null 2>&1 || extra_applications=(umbrielmod nextcloud-office steam vscodium)
    declare -p nautilus_extensions >/dev/null 2>&1 || nautilus_extensions=(nautilus-any-terminal nautilus-collision-extension)
    if ! declare -p debian_only_extras >/dev/null 2>&1; then
        if [[ "$OS_ID" == debian ]]; then debian_only_extras=(libfuse2t64); else debian_only_extras=(); fi
    fi
fi

# ---------- Ubuntu repository components and package-name adaptation ----------
enable_ubuntu_components() {
    [[ "$OS_ID" == ubuntu ]] || return 0
    local changed=0 file tmp
    shopt -s nullglob
    local source_files=(/etc/apt/sources.list.d/*.sources)
    shopt -u nullglob
    for file in "${source_files[@]}"; do
        grep -qE '^Suites:.*(resolute|stonking|noble|questing|plucky|oracular|jammy|focal|\$\{?VERSION_CODENAME\}?)' "$file" 2>/dev/null || continue
        if grep -q '^Components:' "$file"; then
            if ! grep -q '^Components:.*\buniverse\b' "$file" || ! grep -q '^Components:.*\bmultiverse\b' "$file"; then
                tmp="$(mktemp)"
                awk '/^Components:/ { for (i=2; i<=NF; i++) seen[$i]=1; if (!seen["universe"]) $0=$0 " universe"; if (!seen["multiverse"]) $0=$0 " multiverse" } { print }' "$file" > "$tmp"
                install -m 0644 "$tmp" "$file"
                rm -f "$tmp"
                changed=1
            fi
        fi
    done
    # Legacy one-line sources.list support.
    if [[ -f /etc/apt/sources.list ]]; then
        if grep -qE '^deb .* (resolute|stonking|noble|questing|plucky|oracular|jammy|focal)(-updates|-security|-backports)? ' /etc/apt/sources.list; then
            if ! grep -qE '^deb .* (universe|multiverse)' /etc/apt/sources.list; then
                cp -a /etc/apt/sources.list "/etc/apt/sources.list.noctalia-backup.$(date +%Y%m%d%H%M%S)"
                sed -i -E '/^deb / { / universe/! s/$/ universe multiverse/; }' /etc/apt/sources.list
                changed=1
            fi
        fi
    fi
    (( changed )) && success "Enabled universe and multiverse in Ubuntu APT sources." || info "Ubuntu universe/multiverse components already enabled or no editable Ubuntu source file found."
}

map_package_name() {
    local package="$1"
    [[ "$OS_ID" == ubuntu ]] || { printf '%s' "$package"; return; }
    case "$package" in
        libgtk-3-0) printf '%s' libgtk-3-0t64 ;;
        docker-compose) printf '%s' docker-compose-v2 ;;
        fuse) printf '%s' libfuse2t64 ;;
        mesa-va-drivers|mesa-vdpau-drivers) printf '%s' mesa-libgallium ;;
        firmware-linux|firmware-linux-nonfree|firmware-linux-free|firmware-linux-*) printf '%s' linux-firmware ;;
        *) printf '%s' "$package" ;;
    esac
}

enable_debian_components() {
    [[ "$OS_ID" == debian ]] || return 0

    local changed=0 file tmp
    local -a source_files=()
    shopt -s nullglob
    source_files+=(/etc/apt/sources.list.d/*.sources)
    shopt -u nullglob
    [[ -f /etc/apt/sources.list ]] && source_files+=(/etc/apt/sources.list)

    # Update only Debian archive entries for the supported suites. Keep any
    # existing components and add the three Debian non-free components.
    for file in "${source_files[@]}"; do
        tmp="$(mktemp)" || return 1
        if [[ "$file" == *.sources ]]; then
            awk '
                BEGIN { RS=""; ORS="\n\n" }
                {
                    stanza=$0
                    if (stanza ~ /(^|\n)URIs:[^\n]*debian\.org/ && stanza ~ /(^|\n)Suites:[^\n]*(forky|sid)([[:space:]]|$)/) {
                        if (stanza ~ /(^|\n)Components:/) {
                            if (stanza !~ /(^|[[:space:]])contrib([[:space:]]|$)/) sub(/(^|\n)Components:[^\n]*/, "& contrib", stanza)
                            if (stanza !~ /(^|[[:space:]])non-free([[:space:]]|$)/) sub(/(^|\n)Components:[^\n]*/, "& non-free", stanza)
                            if (stanza !~ /(^|[[:space:]])non-free-firmware([[:space:]]|$)/) sub(/(^|\n)Components:[^\n]*/, "& non-free-firmware", stanza)
                        } else {
                            stanza = stanza "\nComponents: main contrib non-free non-free-firmware"
                        }
                    }
                    print stanza
                }
            ' "$file" > "$tmp"
        else
            awk '
                /^[[:space:]]*#/ || /^[[:space:]]*$/ { print; next }
                /^deb(-src)?[[:space:]]/ && /debian\.org/ && /(^|[[:space:]])(forky|sid)(-updates|-security|-backports)?([[:space:]]|$)/ {
                    line=$0
                    if (line !~ /(^|[[:space:]])contrib([[:space:]]|$)/) line=line " contrib"
                    if (line !~ /(^|[[:space:]])non-free([[:space:]]|$)/) line=line " non-free"
                    if (line !~ /(^|[[:space:]])non-free-firmware([[:space:]]|$)/) line=line " non-free-firmware"
                    print line; next
                }
                { print }
            ' "$file" > "$tmp"
        fi
        if ! cmp -s "$file" "$tmp"; then
            cp -a "$file" "$file.noctalia-backup.$(date +%Y%m%d%H%M%S)"
            cat "$tmp" > "$file"
            changed=1
        fi
        rm -f "$tmp"
    done

    if (( changed )); then
        success "Enabled contrib, non-free, and non-free-firmware in Debian APT sources."
    else
        info "Debian non-free components already enabled or no matching official source file found."
    fi
}

setup_noctalia_repository() {
    (( COMPATIBLE )) || { warn "Skipping Noctalia repository setup on an unsupported OS."; return 0; }
    local arch deb tmp
    arch="$(dpkg --print-architecture)"
    if [[ "$arch" != amd64 && "$arch" != arm64 ]]; then
        warn "The Noctalia APT repository documents amd64 and arm64 only; current architecture is $arch."
    fi
    enable_ubuntu_components
    enable_debian_components
    section "Configuring the official Noctalia APT repository"
    tmp="$(mktemp -d)"
    deb="$tmp/nickh-archive-keyring.deb"
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL https://pkg.noctalia.dev/deb/nickh-archive-keyring.deb -o "$deb" || { rm -rf "$tmp"; error "Could not download the Noctalia repository keyring."; return 1; }
    elif command -v wget >/dev/null 2>&1; then
        wget -q https://pkg.noctalia.dev/deb/nickh-archive-keyring.deb -O "$deb" || { rm -rf "$tmp"; error "Could not download the Noctalia repository keyring."; return 1; }
    else
        rm -rf "$tmp"; error "Neither curl nor wget is available to download the Noctalia repository keyring."; return 1
    fi
    if ! dpkg -i "$deb"; then
        rm -rf "$tmp"; error "Could not install the Noctalia repository keyring."; return 1
    fi
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL "https://pkg.noctalia.dev/deb/$NOCTALIA_SOURCE" -o "/etc/apt/sources.list.d/$NOCTALIA_SOURCE" || { rm -rf "$tmp"; error "Could not download $NOCTALIA_SOURCE."; return 1; }
    else
        wget -q "https://pkg.noctalia.dev/deb/$NOCTALIA_SOURCE" -O "/etc/apt/sources.list.d/$NOCTALIA_SOURCE" || { rm -rf "$tmp"; error "Could not download $NOCTALIA_SOURCE."; return 1; }
    fi
    rm -rf "$tmp"
    success "Configured $NOCTALIA_SOURCE."
}

apt_update_once() {
    if (( APT_UPDATE_ATTEMPTED )); then
        (( APT_UPDATE_OK ))
        return
    fi
    APT_UPDATE_ATTEMPTED=1
    section "Refreshing APT package indexes"
    if DEBIAN_FRONTEND=noninteractive apt-get update; then
        APT_UPDATE_OK=1
        record_success "APT package index update"
        return 0
    fi
    record_failure "APT package index update"
    return 1
}

install_apt_group() {
    local label="$1" no_recommends="${2:-no}"; shift 2 || true
    local packages=() item mapped
    for item in "$@"; do
        [[ -n "$item" ]] || continue
        mapped="$(map_package_name "$item")"
        packages+=("$mapped")
    done
    ((${#packages[@]})) || { info "$label: no active packages."; return 0; }
    section "$label"
    apt_update_once || { for item in "${packages[@]}"; do record_failure "$item (APT update failed)"; done; return 1; }
    local -a cmd=(apt-get install -y)
    [[ "$no_recommends" == yes ]] && cmd+=(--no-install-recommends)
    cmd+=("${packages[@]}")
    if DEBIAN_FRONTEND=noninteractive "${cmd[@]}"; then
        for item in "${packages[@]}"; do record_success "APT: $item"; done
    else
        error "APT failed while installing group: $label"
        for item in "${packages[@]}"; do record_failure "APT: $item"; done
        return 1
    fi
}

install_flatpak_group() {
    local label="$1"; shift
    local -a packages=("$@")
    ((${#packages[@]})) || { info "$label: no active applications."; return 0; }
    command -v flatpak >/dev/null 2>&1 || { warn "Flatpak is not installed; skipping $label."; for p in "${packages[@]}"; do record_failure "Flatpak: $p (Flatpak unavailable)"; done; return 1; }
    section "$label"
    flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo || warn "Could not add Flathub; continuing with installation attempts."
    local p
    for p in "${packages[@]}"; do
        if flatpak install --system -y flathub "$p"; then record_success "Flatpak: $p"; else record_failure "Flatpak: $p"; fi
    done
}


install_appimages() {
    local url filename destination
    local -a urls=()
    if (($#)); then
        urls=("$@")
    else
        urls=("${appimages[@]}")
    fi
    ((${#urls[@]})) || { info "AppImages: no active URLs."; return 0; }
    section "AppImages"
    destination="$TARGET_HOME/.local/opt/appimages"
    install -d -o "$TARGET_USER" -g "$(id -gn "$TARGET_USER")" "$destination"
    for url in "${urls[@]}"; do
        [[ "$url" =~ ^https?:// ]] || { warn "Skipping invalid AppImage URL: $url"; record_failure "AppImage: $url (invalid URL)"; continue; }
        filename="${url##*/}"; filename="${filename%%\?*}"
        [[ "$filename" == *.AppImage ]] || filename="${filename:-application}.AppImage"
        info "Downloading $filename"
        if sudo -u "$TARGET_USER" -H curl -fL "$url" -o "$destination/$filename" && chmod 0755 "$destination/$filename" && chown "$TARGET_USER:$(id -gn "$TARGET_USER")" "$destination/$filename"; then
            record_success "AppImage: $filename"
        else
            record_failure "AppImage: $url"
        fi
    done
    info "AppImages were placed in $destination (not launched automatically)."
}

# ---------- Extra application installers (Complete and Manual profiles) ----------
is_package_installed() {
    dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q 'install ok installed'
}

install_local_deb() {
    local label="$1" url="$2" filename="$3" temp_dir deb
    temp_dir="$(mktemp -d)" || return 1
    deb="$temp_dir/$filename"
    section "$label"
    if ! curl -fL --retry 2 --retry-delay 2 "$url" -o "$deb"; then
        rm -rf "$temp_dir"
        error "Could not download $label."
        record_failure "$label (download failed)"
        return 1
    fi
    if DEBIAN_FRONTEND=noninteractive apt-get install -y "$deb"; then
        rm -rf "$temp_dir"
        success "$label installed."
        record_success "$label"
        return 0
    fi
    rm -rf "$temp_dir"
    error "Installation failed for $label."
    record_failure "$label (installation failed)"
    return 1
}

install_nextcloud_office() {
    install_local_deb "Nextcloud Office Desktop Editors" \
        "https://download.nextcloud.com/office/desktopeditors/Nextcloud-Office-DesktopEditors-latest-linux-x64.deb" \
        "nextcloud-office.deb"
}

install_steam() {
    install_local_deb "Steam" \
        "https://cdn.fastly.steamstatic.com/client/installer/steam.deb" \
        "steam.deb"
}

configure_vscodium_repository() {
    local keyring=/usr/share/keyrings/vscodium-archive-keyring.gpg
    local source=/etc/apt/sources.list.d/vscodium.sources
    local temp_key
    case "$(dpkg --print-architecture)" in
        amd64|arm64) ;;
        *) warn "VSCodium's configured repository does not support this architecture; skipping it."; return 1 ;;
    esac
    temp_key="$(mktemp)" || return 1
    if ! curl -fsSL https://gitlab.com/paulcarroty/vscodium-deb-rpm-repo/raw/master/pub.gpg \
        | gpg --dearmor --yes -o "$temp_key"; then
        rm -f "$temp_key"
        error "Could not download or convert the VSCodium repository key."
        return 1
    fi
    install -m 0644 "$temp_key" "$keyring"
    rm -f "$temp_key"
    cat > "$source" <<EOF
Types: deb
URIs: https://download.vscodium.com/debs
Suites: vscodium
Components: main
Architectures: amd64 arm64
Signed-By: $keyring
EOF
    success "Configured the VSCodium APT repository."
}

install_vscodium() {
    section "Extra application: VSCodium"
    if ! configure_vscodium_repository; then
        record_failure "VSCodium (repository setup)"
        return 1
    fi
    # The VSCodium source is added after the mandatory prerequisite install,
    # so refresh indexes once more to make its package visible to APT.
    if ! DEBIAN_FRONTEND=noninteractive apt-get update; then
        error "APT update failed after adding the VSCodium repository."
        record_failure "VSCodium (APT update)"
        return 1
    fi
    if DEBIAN_FRONTEND=noninteractive apt-get install -y codium; then
        success "VSCodium installed."
        record_success "Extra application: VSCodium"
        return 0
    fi
    error "Could not install VSCodium."
    record_failure "Extra application: VSCodium"
    return 1
}

nautilus_is_installed() {
    is_package_installed nautilus
}

install_nautilus_any_terminal() {
    local url temp_dir deb
    section "Nautilus extension: Open Any Terminal"
    if ! nautilus_is_installed; then
        warn "Skipping Open Any Terminal: Nautilus is not installed."
        record_skip "Nautilus extension: Open Any Terminal (Nautilus not installed)"
        return 0
    fi
    url="https://github.com/Stunkymonkey/nautilus-open-any-terminal/releases/download/0.8.3/nautilus-extension-any-terminal_0.8.3-1_all.deb"
    temp_dir="$(mktemp -d)" || { record_failure "Nautilus Open Any Terminal"; return 1; }
    deb="$temp_dir/nautilus-extension-any-terminal.deb"
    if ! curl -fL --retry 2 "$url" -o "$deb"; then
        rm -rf "$temp_dir"
        error "Could not download Open Any Terminal."
        record_failure "Nautilus extension: Open Any Terminal"
        return 1
    fi
    if ! DEBIAN_FRONTEND=noninteractive apt-get install -y "$deb"; then
        rm -rf "$temp_dir"
        error "Could not install Open Any Terminal."
        record_failure "Nautilus extension: Open Any Terminal"
        return 1
    fi
    rm -rf "$temp_dir"
    if command -v glib-compile-schemas >/dev/null 2>&1; then
        glib-compile-schemas /usr/share/glib-2.0/schemas || warn "Could not compile the system GLib schemas."
    fi
    if [[ "$TARGET_USER" != root ]] && command -v gsettings >/dev/null 2>&1; then
        sudo -u "$TARGET_USER" -H gsettings set com.github.stunkymonkey.nautilus-open-any-terminal terminal alacritty \
            || warn "Could not set the Open Any Terminal default terminal for $TARGET_USER."
    fi
    success "Open Any Terminal installed."
    record_success "Nautilus extension: Open Any Terminal"
}

install_nautilus_collision() {
    local temp_dir
    section "Nautilus extension: Collision"
    if ! nautilus_is_installed; then
        warn "Skipping Collision extension: Nautilus is not installed."
        record_skip "Nautilus extension: Collision (Nautilus not installed)"
        return 0
    fi
    install_apt_group "Collision extension build dependencies" no nautilus-python make || {
        record_failure "Nautilus extension: Collision (dependencies)"
        return 1
    }
    temp_dir="$(mktemp -d)" || { record_failure "Nautilus extension: Collision"; return 1; }
    if git clone --depth 1 https://github.com/GeopJr/Collision.git "$temp_dir/Collision" \
        && make -C "$temp_dir/Collision" install_nautilus_extension; then
        rm -rf "$temp_dir"
        success "Collision Nautilus extension installed."
        record_success "Nautilus extension: Collision"
        return 0
    fi
    rm -rf "$temp_dir"
    error "Could not build or install the Collision Nautilus extension."
    record_failure "Nautilus extension: Collision"
    return 1
}

install_debian_libfuse2t64() {
    local temp_dir deb arch
    section "Debian-only extra: libfuse2t64"
    if [[ "$OS_ID" != debian ]]; then
        warn "Skipping libfuse2t64: this bundled legacy .deb installer is Debian-only."
        record_skip "libfuse2t64 (Debian only)"
        return 0
    fi
    arch="$(dpkg --print-architecture)"
    if [[ "$arch" != amd64 ]]; then
        warn "Skipping the bundled libfuse2t64 .deb: it is only provided here for amd64 (detected: $arch)."
        record_skip "libfuse2t64 (unsupported architecture: $arch)"
        return 0
    fi
    temp_dir="$(mktemp -d)" || { record_failure "libfuse2t64"; return 1; }
    deb="$temp_dir/libfuse2t64.deb"
    if ! curl -fL --retry 2 \
        "https://ftp.debian.org/debian/pool/main/f/fuse/libfuse2t64_2.9.9-9_amd64.deb" -o "$deb"; then
        rm -rf "$temp_dir"
        error "Could not download the Debian libfuse2t64 package."
        record_failure "Debian-only extra: libfuse2t64 (download failed)"
        return 1
    fi
    if DEBIAN_FRONTEND=noninteractive apt-get install -y "$deb"; then
        rm -rf "$temp_dir"
        success "Debian libfuse2t64 installed."
        record_success "Debian-only extra: libfuse2t64"
        return 0
    fi
    rm -rf "$temp_dir"
    error "Could not install Debian libfuse2t64."
    record_failure "Debian-only extra: libfuse2t64"
    return 1
}

# Shared dispatchers keep helper installers consistent across all profiles
# and the Manual Install picker.
install_umbrielmod() {
    section "Extra application: Umbrielmod"

    if runuser -u "$TARGET_USER" -- env \
        HOME="$TARGET_HOME" \
        USER="$TARGET_USER" \
        LOGNAME="$TARGET_USER" \
        bash -o pipefail -c \
        'curl -fsSL https://raw.githubusercontent.com/dMopp/umbrielmod/main/install.sh | bash -s -- --install --yes'; then

        success "Umbrielmod installed."
        record_success "Extra application: Umbrielmod"
        return 0
    fi

    error "Could not install Umbrielmod."
    record_failure "Extra application: Umbrielmod"
    return 1
}

install_extra_application_items() {
    local item
    for item in "$@"; do
        case "$item" in
            umbrielmod) install_umbrielmod || true ;;
            nextcloud-office) install_nextcloud_office || true ;;
            steam) install_steam || true ;;
            vscodium) install_vscodium || true ;;
            *) warn "Unknown extra application '$item'; skipping."; record_skip "Unknown extra application: $item" ;;
        esac
    done
}

install_nautilus_extension_items() {
    local item
    for item in "$@"; do
        case "$item" in
            nautilus-any-terminal) install_nautilus_any_terminal || true ;;
            nautilus-collision-extension) install_nautilus_collision || true ;;
            *) warn "Unknown Nautilus extension '$item'; skipping."; record_skip "Unknown Nautilus extension: $item" ;;
        esac
    done
}

install_debian_extra_items() {
    local item
    for item in "$@"; do
        case "$item" in
            libfuse2t64)
                if [[ "$OS_ID" == debian ]]; then
                    install_debian_libfuse2t64 || true
                else
                    warn "Skipping libfuse2t64: it is a Debian-only extra."
                    record_skip "libfuse2t64 (Debian only)"
                fi
                ;;
            *) warn "Unknown Debian-only extra '$item'; skipping."; record_skip "Unknown Debian-only extra: $item" ;;
        esac
    done
}

# ---------- Post-install system customization ----------
WALLPAPER_REPOSITORY="https://github.com/dharmx/walls.git"
DOTFILES_REPOSITORY="https://github.com/GERALTdTATUI/debian-noctalia-shell-installation-script.git"

prompt_yes_no() {
    local prompt="$1" answer
    read -r -p "$prompt [Y/n] " answer
    [[ -z "$answer" || "$answer" =~ ^[Yy]$ ]]
}

expand_target_path() {
    local path="$1"
    case "$path" in
        "~") printf '%s' "$TARGET_HOME" ;;
        "~/"*) printf '%s/%s' "$TARGET_HOME" "${path#~/}" ;;
        /*) printf '%s' "$path" ;;
        *) printf '%s/%s' "$TARGET_HOME" "$path" ;;
    esac
}

run_as_target_user() {
    if [[ "$TARGET_USER" == root ]]; then
        "$@"
    else
        sudo -u "$TARGET_USER" -H "$@"
    fi
}

clone_repository_subdirectory() {
    local repository_url="$1" destination="$2" relative_path="$3"
    run_as_target_user git clone --depth 1 --filter=blob:none --no-checkout "$repository_url" "$destination" \
        && run_as_target_user git -C "$destination" sparse-checkout init --no-cone \
        && run_as_target_user git -C "$destination" sparse-checkout set --no-cone "/$relative_path/" \
        && run_as_target_user git -C "$destination" checkout --force
}

# Plymouth is configured only when the user selected the 'plymouth' package
# in this run. Installing only plymouth-themes does not trigger boot changes.
add_splash_to_grub() {
    local grub_file=/etc/default/grub tmp changed=0
    [[ -f "$grub_file" ]] || { error "$grub_file does not exist; cannot configure GRUB splash."; return 1; }
    tmp="$(mktemp)" || return 1
    awk '
        /^[[:space:]]*GRUB_CMDLINE_LINUX_DEFAULT[[:space:]]*=/ {
            line=$0
            eq=index(line, "=")
            prefix=substr(line, 1, eq)
            value=substr(line, eq+1)
            sub(/^[[:space:]]*/, "", value)
            quote=substr(value, 1, 1)
            if (quote == "\"" || quote == "\047") {
                close_pos=index(substr(value, 2), quote)
                if (close_pos > 0) {
                    updated=1
                    params=substr(value, 2, close_pos-1)
                    suffix=substr(value, close_pos+2)
                    if (params !~ /(^|[[:space:]])splash([[:space:]]|$)/) params=params (params == "" ? "" : " ") "splash"
                    $0=prefix quote params quote suffix
                }
            }
        }
        { print }
        END { if (!updated) exit 2 }
    ' "$grub_file" > "$tmp" || { rm -f "$tmp"; error "Could not find a quoted GRUB_CMDLINE_LINUX_DEFAULT assignment."; return 1; }
    if ! cmp -s "$grub_file" "$tmp"; then
        cp -a "$grub_file" "$grub_file.noctalia-backup.$(date +%Y%m%d%H%M%S)" || { rm -f "$tmp"; return 1; }
        cat "$tmp" > "$grub_file" || { rm -f "$tmp"; return 1; }
        changed=1
    fi
    rm -f "$tmp"
    if (( changed )); then success "Added 'splash' to GRUB_CMDLINE_LINUX_DEFAULT (backup created)."; else info "GRUB already has the splash kernel parameter."; fi
    command -v update-grub >/dev/null 2>&1 || { error "update-grub is unavailable; GRUB configuration was edited but not rebuilt."; return 1; }
    update-grub || { error "update-grub failed."; return 1; }
}

list_plymouth_themes() {
    local listed=""
    if command -v plymouth-set-default-theme >/dev/null 2>&1; then
        listed="$(plymouth-set-default-theme --list 2>/dev/null | awk 'NF {print $1}' || true)"
    fi
    if [[ -n "$listed" ]]; then
        printf '%s\n' "$listed"
    else
        find /usr/share/plymouth/themes -mindepth 2 -maxdepth 2 -name '*.plymouth' -printf '%h\n' 2>/dev/null | xargs -r -n1 basename
    fi
}

configure_plymouth() {
    local theme themes=() default_index=1 index=0 choice
    (( PLYMOUTH_INSTALL_REQUESTED )) || return 0
    if ! is_package_installed plymouth || ! command -v plymouth-set-default-theme >/dev/null 2>&1; then
        warn "Plymouth was selected, but its package or theme utility is unavailable; skipping boot splash configuration."
        record_skip "Plymouth configuration (Plymouth not installed or utility unavailable)"
        return 0
    fi

    section "Plymouth boot splash configuration"
    if [[ "$INSTALL_PROFILE" == complete || "$INTERACTIVE" == 0 ]]; then
        theme=bgrt
        if ! list_plymouth_themes | grep -Fxq "$theme"; then
            warn "The 'bgrt' theme is not listed as installed; Plymouth configuration was skipped."
            record_skip "Plymouth theme bgrt (not available)"
            return 0
        fi
        info "Complete Install selects the 'bgrt' theme automatically."
    else
        mapfile -t themes < <(list_plymouth_themes | sort -u)
        if ((${#themes[@]} == 0)); then
            warn "No installed Plymouth themes were found."
            record_skip "Plymouth theme selection (no themes found)"
            return 0
        fi
        printf 'Available Plymouth themes:\n'
        for theme in "${themes[@]}"; do printf '  %2d) %s\n' "$((++index))" "$theme"; done
        read -r -p "Choose a theme [1-${#themes[@]}] (default: bgrt when available, otherwise 1): " choice
        if [[ -z "$choice" ]]; then
            for index in "${!themes[@]}"; do
                if [[ "${themes[$index]}" == bgrt ]]; then default_index=$((index+1)); break; fi
            done
            choice="$default_index"
        fi
        if [[ ! "$choice" =~ ^[0-9]+$ ]] || (( choice < 1 || choice > ${#themes[@]} )); then
            warn "Invalid Plymouth theme selection; leaving the current theme unchanged."
            record_skip "Plymouth theme selection (invalid choice)"
            return 0
        fi
        theme="${themes[$((choice-1))]}"
    fi

    if ! add_splash_to_grub; then
        warn "Could not fully update GRUB. Plymouth theme will still be applied."
    fi
    if plymouth-set-default-theme -R "$theme"; then
        success "Plymouth theme '$theme' selected and initramfs rebuilt."
        record_success "Plymouth theme: $theme"
    else
        error "Could not apply Plymouth theme '$theme'."
        record_failure "Plymouth theme: $theme"
    fi
}

install_wallpapers() {
    local repo_dir relative_path destination target_dir repo_url input_value
    section "Wallpaper collection"
    if [[ "$WALLPAPERS_ENABLED" != yes ]]; then
        record_skip "Wallpaper collection (disabled by command-line option)"
        return 0
    fi
    if (( INTERACTIVE && ! WALLPAPERS_EXPLICIT )) && ! prompt_yes_no "Would you like to download a wallpaper collection?"; then
        record_skip "Wallpaper collection (declined)"
        return 0
    fi
    repo_url="$WALLPAPER_REPOSITORY"
    relative_path="nord"
    if (( INTERACTIVE )); then
        read -r -p "GitHub repository [$WALLPAPER_REPOSITORY]: " input_value
        repo_url="${input_value:-$WALLPAPER_REPOSITORY}"
        read -r -p "Folder inside the repository [nord]: " input_value
        relative_path="${input_value:-nord}"
    fi
    if [[ ! "$relative_path" =~ ^[[:alnum:]_.-]+(/[[:alnum:]_.-]+)*$ || "$relative_path" == *".."* ]]; then
        error "The repository folder must be a safe relative directory path."
        record_failure "Wallpaper collection (invalid repository path)"
        return 1
    fi
    destination="$TARGET_HOME/Pictures/Wallpapers"
    if (( INTERACTIVE )); then
        read -r -p "Wallpaper destination [~/Pictures/Wallpapers]: " input_value
        destination="${input_value:-$TARGET_HOME/Pictures/Wallpapers}"
    fi
    destination="$(expand_target_path "$destination")"
    repo_dir="$(mktemp -d)" || { record_failure "Wallpaper collection (temporary directory)"; return 1; }
    chown "$TARGET_USER:$(id -gn "$TARGET_USER")" "$repo_dir"
    if ! clone_repository_subdirectory "$repo_url" "$repo_dir/repository" "$relative_path"; then
        rm -rf "$repo_dir"
        error "Could not retrieve '$relative_path' from $repo_url."
        record_failure "Wallpaper collection (download failed)"
        return 1
    fi
    target_dir="$destination/${relative_path##*/}"
    if [[ ! -d "$repo_dir/repository/$relative_path" ]]; then
        rm -rf "$repo_dir"
        error "The requested folder '$relative_path' does not exist in the repository."
        record_failure "Wallpaper collection (folder not found)"
        return 1
    fi
    if [[ -e "$target_dir" ]] && (( INTERACTIVE )) && ! prompt_yes_no "'$target_dir' already exists. Merge and overwrite matching files?"; then
        rm -rf "$repo_dir"
        record_skip "Wallpaper collection (destination already exists)"
        return 0
    fi
    install -d -o "$TARGET_USER" -g "$(id -gn "$TARGET_USER")" "$destination"
    if rsync -a "$repo_dir/repository/$relative_path/" "$target_dir/"; then
        chown -R "$TARGET_USER:$(id -gn "$TARGET_USER")" "$target_dir"
        rm -rf "$repo_dir"
        success "Wallpapers copied to $target_dir."
        record_success "Wallpaper collection: $target_dir"
        return 0
    fi
    rm -rf "$repo_dir"
    error "Could not copy the wallpaper collection."
    record_failure "Wallpaper collection (copy failed)"
    return 1
}

package_relation_allows_path() {
    local relative_path="$1" package
    local -a packages=()
    local found=0
    [[ -n "${PACKAGE_RELATIONS[$relative_path]:-}" ]] || return 0
    IFS=',' read -r -a packages <<< "${PACKAGE_RELATIONS[$relative_path]}"
    for package in "${packages[@]}"; do
        package="${package#"${package%%[![:space:]]*}"}"
        package="${package%"${package##*[![:space:]]}"}"
        [[ -n "$package" ]] || continue
        if is_package_installed "$package"; then found=1; break; fi
    done
    (( found ))
}

copy_shell_configuration() {
    local mode="$1" repo_dir source_dir relation_file line relative_path package_list package
    local -a excludes=() packages=()
    declare -gA PACKAGE_RELATIONS=()
    repo_dir="$(mktemp -d)" || { record_failure "Shell configuration (temporary directory)"; return 1; }
    chown "$TARGET_USER:$(id -gn "$TARGET_USER")" "$repo_dir"
    if ! clone_repository_subdirectory "$DOTFILES_REPOSITORY" "$repo_dir/repository" home_folder; then
        rm -rf "$repo_dir"
        error "Could not retrieve the home_folder directory from the dotfiles repository."
        record_failure "Shell configuration (repository download failed)"
        return 1
    fi
    source_dir="$repo_dir/repository/home_folder"
    relation_file="$source_dir/package_relation.txt"
    if [[ ! -d "$source_dir" || ! -f "$relation_file" ]]; then
        rm -rf "$repo_dir"
        error "The repository does not contain home_folder/package_relation.txt."
        record_failure "Shell configuration (required files missing)"
        return 1
    fi

    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ "$line" =~ ^[[:space:]]*# || "$line" != *"->"* ]] && continue
        relative_path="${line%%->*}"
        package_list="${line#*->}"
        relative_path="${relative_path#"${relative_path%%[![:space:]]*}"}"
        relative_path="${relative_path%"${relative_path##*[![:space:]]}"}"
        package_list="${package_list#"${package_list%%[![:space:]]*}"}"
        package_list="${package_list%"${package_list##*[![:space:]]}"}"
        [[ -n "$relative_path" && "$relative_path" != /* && "$relative_path" != *".."* ]] || continue
        PACKAGE_RELATIONS["$relative_path"]="$package_list"
    done < "$relation_file"

    if [[ "$mode" == umbriel ]]; then
        if [[ -d "$source_dir/.config/umbriel" ]]; then
            if package_relation_allows_path ".config/umbriel"; then
                excludes+=(--include='/.config/' --include='/.config/umbriel/***' --exclude='/*')
            else
                warn "Umbriel configuration was not copied because Umbriel is not installed."
                rm -rf "$repo_dir"
                record_skip "Umbriel configuration (Umbriel not installed)"
                return 0
            fi
        else
            warn "The repository does not contain home_folder/.config/umbriel."
            rm -rf "$repo_dir"
            record_failure "Umbriel configuration (directory missing)"
            return 1
        fi
    else
        for relative_path in "${!PACKAGE_RELATIONS[@]}"; do
            if ! package_relation_allows_path "$relative_path"; then
                warn "Skipping '$relative_path': none of its associated packages are installed (${PACKAGE_RELATIONS[$relative_path]})."
                excludes+=(--exclude="/$relative_path" --exclude="/$relative_path/***")
            fi
        done
    fi

    if [[ "$mode" == umbriel ]]; then
        if run_as_target_user rsync -a --backup --suffix=".noctalia-backup-$(date +%Y%m%d%H%M%S)" \
            "${excludes[@]}" "$source_dir/" "$TARGET_HOME/"; then
            rm -rf "$repo_dir"
            success "Umbriel configuration copied."
            record_success "Shell configuration: Umbriel only"
            return 0
        fi
    else
        if run_as_target_user rsync -a --backup --suffix=".noctalia-backup-$(date +%Y%m%d%H%M%S)" \
            --exclude='/package_relation.txt' "${excludes[@]}" "$source_dir/" "$TARGET_HOME/"; then
            rm -rf "$repo_dir"
            success "Default shell configuration copied (existing files backed up)."
            record_success "Shell configuration: all eligible settings"
            return 0
        fi
    fi
    rm -rf "$repo_dir"
    error "Could not copy the shell configuration."
    record_failure "Shell configuration (copy failed)"
    return 1
}

configure_flatpak_theme_access() {
    command -v flatpak >/dev/null 2>&1 || return 0
    if [[ "$FLATPAK_THEME_ACCESS" != yes ]]; then
        record_skip "Flatpak GTK theme overrides (disabled by command-line option)"
        return 0
    fi
    if (( INTERACTIVE && ! FLATPAK_THEME_ACCESS_EXPLICIT )) && ! prompt_yes_no "Allow Flatpak applications to read the user's GTK themes and GTK settings?"; then
        record_skip "Flatpak GTK theme overrides (declined)"
        return 0
    fi
    local override
    for override in \
        '--filesystem=xdg-data/themes:ro' \
        '--filesystem=xdg-config/gtk-3.0:ro' \
        '--filesystem=xdg-config/gtk-4.0:ro'; do
        if run_as_target_user flatpak --user override "$override"; then
            :
        else
            error "Could not apply Flatpak override: $override"
            record_failure "Flatpak override: $override"
            return 1
        fi
    done
    success "Flatpak GTK theme access configured."
    record_success "Flatpak GTK theme overrides"
}

configure_fastfetch_bashrc() {
    local bashrc="$TARGET_HOME/.bashrc"
    is_package_installed fastfetch || return 0
    if (( INTERACTIVE )) && ! prompt_yes_no "Run fastfetch automatically when opening Bash?"; then
        record_skip "Fastfetch Bash startup (declined)"
        return 0
    fi
    touch "$bashrc"
    if ! grep -qF '# BEGIN Noctalia installer fastfetch' "$bashrc"; then
        printf '\n# BEGIN Noctalia installer fastfetch\nif [[ $- == *i* ]] && command -v fastfetch >/dev/null 2>&1; then\n    fastfetch\nfi\n# END Noctalia installer fastfetch\n' >> "$bashrc"
    fi
    chown "$TARGET_USER:$(id -gn "$TARGET_USER")" "$bashrc"
    success "Fastfetch added to $bashrc."
    record_success "Fastfetch Bash startup"
}

configure_noctalia_greeter_sync() {
    if ! is_package_installed noctalia || ! is_package_installed pkexec || ! is_package_installed noctalia-greeter; then
        return 0
    fi
    section "Noctalia Greeter theme synchronization"
    if (( INTERACTIVE )) && ! prompt_yes_no "Enable passwordless Noctalia theme synchronization with the greeter?"; then
        record_skip "Noctalia Greeter theme synchronization (declined)"
        return 0
    fi
    if command -v noctalia-greeter >/dev/null 2>&1 && noctalia-greeter passwordless-sync enable "$TARGET_USER"; then
        success "Noctalia Greeter theme synchronization enabled for $TARGET_USER."
        record_success "Noctalia Greeter passwordless theme synchronization"
    else
        error "Could not enable Noctalia Greeter theme synchronization."
        record_failure "Noctalia Greeter passwordless theme synchronization"
    fi
}

system_customizations() {
    local config_choice config_choice_input
    section "System customizations"
    install_wallpapers || true

    section "Default shell configuration"
    config_choice="${HOME_CONFIG_LEVEL:-all}"
    if (( INTERACTIVE && ! HOME_CONFIG_EXPLICIT )); then
        if prompt_yes_no "Would you like to install the default Noctalia/Umbriel shell configuration?"; then
            printf '%s\n' \
                "This configuration includes the adw-gtk3 theme, default Noctalia and Umbriel settings." \
                "The Noctalia settings apply theme preferences to GTK, Qt and KDE applications." \
                "This can cause appearance conflicts with an existing desktop environment or application-specific themes."
            printf '\n  1) Copy all eligible default configurations\n  2) Copy only the Umbriel configuration (Umbriel settings are required for the intended experience)\n  3) Do not copy any configuration\n'
            read -r -p "Choose [1-3] (default: 1): " config_choice_input
            case "$config_choice_input" in 1|2|3) config_choice="$config_choice_input" ;; *) config_choice=1 ;; esac
        else
            config_choice=none
        fi
    fi
    case "$config_choice" in
        all|1)
            if copy_shell_configuration all; then
                if command -v flatpak >/dev/null 2>&1 && is_package_installed noctalia; then
                    configure_flatpak_theme_access || true
                fi
            fi
            ;;
        umbriel|2) copy_shell_configuration umbriel || true ;;
        none|3) record_skip "Default shell configuration (not selected)" ;;
        *) warn "Unknown home configuration level '$config_choice'; skipping."; record_skip "Default shell configuration (invalid level)" ;;
    esac

    configure_fastfetch_bashrc || true
    configure_noctalia_greeter_sync || true
}


# ---------- Installation profiles ----------
install_core_group() {
    local key="$1" label="$2"
    shift 2
    if [[ "${GROUP_ENABLED[$key]:-yes}" != yes ]]; then
        record_skip "$label (disabled by command-line option)"
        return 0
    fi
    install_apt_group "$label" no "$@" || true
}

install_umbriel_core() {
    install_core_group window-compositor "Window compositor" "${window_compositor[@]}"
    install_core_group desktop-shell "Desktop shell" "${desktop_shell[@]}"
    install_core_group desktop-portal "Desktop portal integration" "${desktop_portal_integration[@]}"
}

install_optional_group() {
    local key="$1" label="$2" array_name="$3" mode="$4"
    shift 4
    local -a items=("$@")
    ((${#items[@]})) || { info "$label: no active entries."; return 0; }
    [[ "${GROUP_ENABLED[$key]:-yes}" == yes ]] || {
        record_skip "$label (disabled by command-line option)"
        return 0
    }
    if (( INTERACTIVE )) && [[ "${GROUP_CLI_OVERRIDDEN[$key]:-0}" != 1 ]]; then
        prompt_yes_no "Install $label?" || {
            record_skip "$label (declined)"
            return 0
        }
    fi
    if [[ "$key" == boot-splash ]]; then
        local item
        for item in "${items[@]}"; do [[ "$item" == plymouth ]] && PLYMOUTH_INSTALL_REQUESTED=1; done
    fi
    case "$mode" in
        apt) install_apt_group "$label" no "${items[@]}" || true ;;
        apt-no-recommends) install_apt_group "$label" yes "${items[@]}" || true ;;
        flatpak) install_flatpak_group "$label" "${items[@]}" || true ;;
        appimages) install_appimages "${items[@]}" || true ;;
        extra) install_extra_application_items "${items[@]}" ;;
        nautilus) install_nautilus_extension_items "${items[@]}" ;;
        debian) install_debian_extra_items "${items[@]}" ;;
    esac
}

install_core() {
    install_umbriel_core
    install_optional_group extra-applications "Umbrielmod" extra_applications extra umbrielmod
}

install_desktop_extras() {
    install_umbriel_core
    install_optional_group security-integration "Desktop security integration" desktop_security_integration apt "${desktop_security_integration[@]}"
    install_optional_group gtk-integration "GTK platform integration" gtk_platform_integration apt "${gtk_platform_integration[@]}"
    install_optional_group qt-integration "Qt platform integration" qt6_platform_integration apt "${qt6_platform_integration[@]}"
    install_optional_group software-managers "Software managers" software_managers apt "${software_managers[@]}"
    install_optional_group software-stores "Software stores" software_stores apt "${software_stores[@]}"
    install_optional_group software-extras "Software extras" software_extras apt "${software_extras[@]}"
    install_optional_group software-extras-no-recommends "Software extras (without recommends)" software_extras_without_recommends apt-no-recommends "${software_extras_without_recommends[@]}"
    install_optional_group flatpaks "Flatpak applications" flatpaks flatpak "${flatpaks[@]}"
    install_optional_group extra-applications "Extra Applications & Installers" extra_applications extra "${extra_applications[@]}"
    install_optional_group nautilus-extensions "Nautilus extensions" nautilus_extensions nautilus "${nautilus_extensions[@]}"
}

install_complete() {
    install_optional_group general-firmware "General firmware" general_firmware apt "${general_firmware[@]}"
    install_optional_group network-firmware "Network firmware and tools" network_firmware apt "${network_firmware[@]}"
    install_optional_group graphics-firmware "Graphics firmware and drivers" graphics_firmware apt "${graphics_firmware[@]}"
    install_optional_group boot-splash "Boot splash" boot_splash apt "${boot_splash[@]}"
    install_optional_group display-manager "Display manager" display_manager apt "${display_manager[@]}"
    install_umbriel_core
    install_optional_group security-integration "Desktop security integration" desktop_security_integration apt "${desktop_security_integration[@]}"
    install_optional_group gtk-integration "GTK platform integration" gtk_platform_integration apt "${gtk_platform_integration[@]}"
    install_optional_group qt-integration "Qt platform integration" qt6_platform_integration apt "${qt6_platform_integration[@]}"
    install_optional_group software-managers "Software managers" software_managers apt "${software_managers[@]}"
    install_optional_group software-stores "Software stores" software_stores apt "${software_stores[@]}"
    install_optional_group software-extras "Software extras" software_extras apt "${software_extras[@]}"
    install_optional_group software-extras-no-recommends "Software extras (without recommends)" software_extras_without_recommends apt-no-recommends "${software_extras_without_recommends[@]}"
    install_optional_group flatpaks "Flatpak applications" flatpaks flatpak "${flatpaks[@]}"
    install_optional_group appimages "AppImages" appimages appimages "${appimages[@]}"
    install_optional_group extra-applications "Extra Applications & Installers" extra_applications extra "${extra_applications[@]}"
    install_optional_group nautilus-extensions "Nautilus extensions" nautilus_extensions nautilus "${nautilus_extensions[@]}"
    install_optional_group debian-extras "Debian-only extras" debian_only_extras debian "${debian_only_extras[@]}"
}

# ---------- Manual section selection ----------
manual_select_array() {
    local label="$1" array_name="$2" mode answer item index=0
    local -n source_array="$array_name"
    local selected=()
    ((${#source_array[@]})) || { info "$label: no active entries."; return 0; }
    case "$array_name" in
        window_compositor) [[ "${GROUP_ENABLED[window-compositor]}" == yes ]] || return 0 ;;
        desktop_shell) [[ "${GROUP_ENABLED[desktop-shell]}" == yes ]] || return 0 ;;
        desktop_portal_integration) [[ "${GROUP_ENABLED[desktop-portal]}" == yes ]] || return 0 ;;
        general_firmware) [[ "${GROUP_ENABLED[general-firmware]}" == yes ]] || return 0 ;;
        network_firmware) [[ "${GROUP_ENABLED[network-firmware]}" == yes ]] || return 0 ;;
        graphics_firmware) [[ "${GROUP_ENABLED[graphics-firmware]}" == yes ]] || return 0 ;;
        boot_splash) [[ "${GROUP_ENABLED[boot-splash]}" == yes ]] || return 0 ;;
        display_manager) [[ "${GROUP_ENABLED[display-manager]}" == yes ]] || return 0 ;;
        desktop_security_integration) [[ "${GROUP_ENABLED[security-integration]}" == yes ]] || return 0 ;;
        gtk_platform_integration) [[ "${GROUP_ENABLED[gtk-integration]}" == yes ]] || return 0 ;;
        qt6_platform_integration) [[ "${GROUP_ENABLED[qt-integration]}" == yes ]] || return 0 ;;
        software_managers) [[ "${GROUP_ENABLED[software-managers]}" == yes ]] || return 0 ;;
        software_stores) [[ "${GROUP_ENABLED[software-stores]}" == yes ]] || return 0 ;;
        software_extras) [[ "${GROUP_ENABLED[software-extras]}" == yes ]] || return 0 ;;
        software_extras_without_recommends) [[ "${GROUP_ENABLED[software-extras-no-recommends]}" == yes ]] || return 0 ;;
        flatpaks) [[ "${GROUP_ENABLED[flatpaks]}" == yes ]] || return 0 ;;
        appimages) [[ "${GROUP_ENABLED[appimages]}" == yes ]] || return 0 ;;
        extra_applications) [[ "${GROUP_ENABLED[extra-applications]}" == yes ]] || return 0 ;;
        nautilus_extensions) [[ "${GROUP_ENABLED[nautilus-extensions]}" == yes ]] || return 0 ;;
        debian_only_extras) [[ "${GROUP_ENABLED[debian-extras]}" == yes ]] || return 0 ;;
    esac

    section "$label"
    printf 'Available packages/items:\n'
    for item in "${source_array[@]}"; do
        printf '  %2d) %s\n' "$((++index))" "$item"
    done

    if [[ "$array_name" == essential ]]; then
        info "Essential packages are installed automatically; no selection is needed."
        return 0
    fi

    printf '\n[A]ll in section  [S]elect individually  [N]one: '
    read -r mode
    case "$mode" in
        [Aa]) selected=("${source_array[@]}") ;;
        [Ss])
            index=0
            for item in "${source_array[@]}"; do
                ((index+=1))
                read -r -p "Install [$index] '$item'? [y/N] " answer
                [[ "$answer" =~ ^[Yy]$ ]] && selected+=("$item")
            done
            ;;
        *) info "Skipping $label."; return 0 ;;
    esac
    ((${#selected[@]})) || { info "No entries selected in $label."; return 0; }
    if [[ "$array_name" == boot_splash ]]; then
        for item in "${selected[@]}"; do
            [[ "$item" == plymouth ]] && PLYMOUTH_INSTALL_REQUESTED=1
        done
    fi
    case "$array_name" in
        flatpaks) install_flatpak_group "$label" "${selected[@]}" || true ;;
        appimages) install_appimages "${selected[@]}" || true ;;
        extra_applications) install_extra_application_items "${selected[@]}" ;;
        nautilus_extensions) install_nautilus_extension_items "${selected[@]}" ;;
        debian_only_extras) install_debian_extra_items "${selected[@]}" ;;
        software_extras_without_recommends) install_apt_group "$label" yes "${selected[@]}" || true ;;
        *) install_apt_group "$label" no "${selected[@]}" || true ;;
    esac
}

manual_install() {
    manual_select_array "0. Essential" essential
    manual_select_array "General Firmware" general_firmware
    manual_select_array "Network Firmware" network_firmware
    manual_select_array "Graphics Firmware" graphics_firmware
    manual_select_array "Boot Splash" boot_splash
    manual_select_array "Display Manager" display_manager
    manual_select_array "Window Compositor" window_compositor
    manual_select_array "Desktop Shell" desktop_shell
    manual_select_array "Desktop Security Integration" desktop_security_integration
    manual_select_array "Desktop Portal Integration" desktop_portal_integration
    manual_select_array "GTK Platform Integration" gtk_platform_integration
    manual_select_array "Qt6 Platform Integration" qt6_platform_integration
    manual_select_array "Software Managers" software_managers
    manual_select_array "Software Stores" software_stores
    manual_select_array "Software Extras" software_extras
    manual_select_array "Software Extras (without recommends)" software_extras_without_recommends
    manual_select_array "Flatpaks" flatpaks
    manual_select_array "AppImages" appimages
    manual_select_array "Extra Applications & Installers" extra_applications
    manual_select_array "Nautilus Extensions (requires Nautilus)" nautilus_extensions
    manual_select_array "Debian-only Extras" debian_only_extras
}

show_summary() {
    section "Installation summary"
    printf '%sSucceeded: %d%s\n' "$GREEN" "${#SUCCESS_ITEMS[@]}" "$RESET"
    for item in "${SUCCESS_ITEMS[@]}"; do printf '  %s+%s %s\n' "$GREEN" "$RESET" "$item"; done
    printf '%sFailed: %d%s\n' "$RED" "${#FAILED_ITEMS[@]}" "$RESET"
    for item in "${FAILED_ITEMS[@]}"; do printf '  %s-%s %s\n' "$RED" "$RESET" "$item"; done
    printf '%sSkipped: %d%s\n' "$YELLOW" "${#SKIPPED_ITEMS[@]}" "$RESET"
    for item in "${SKIPPED_ITEMS[@]}"; do printf '  %s~%s %s\n' "$YELLOW" "$RESET" "$item"; done
    if ((${#FAILED_ITEMS[@]})); then
        warn "Some operations failed. Review the messages above before rebooting."
    else
        success "All attempted installation operations completed successfully."
    fi
}

prepare_installation() {
    section "Preparing the system"
    warn "Essential packages are mandatory prerequisites and will be installed automatically without confirmation."

    # Enable the distribution-specific repository components before refreshing APT.
    enable_debian_components
    enable_ubuntu_components

    APT_UPDATE_ATTEMPTED=0
    APT_UPDATE_OK=0
    apt_update_once || warn "The initial APT update failed; package installation may be incomplete."
    install_apt_group "0. Essential (automatic prerequisites)" no "${essential[@]}" || true

    # The Noctalia repository is configured after essentials so curl/wget and
    # gpg are available even on a minimal netinstall. Refresh indexes again so
    # packages from this newly added source are visible to subsequent groups.
    if (( COMPATIBLE )); then
        if setup_noctalia_repository; then
            APT_UPDATE_ATTEMPTED=0
            APT_UPDATE_OK=0
            apt_update_once || warn "APT update failed after adding the Noctalia repository."
        else
            warn "Noctalia repository setup failed; the rest of the selected profile will still be attempted."
        fi
    else
        warn "Skipping automatic Noctalia repository setup on an unsupported distribution."
    fi
}

main_menu() {
    local choice
    while true; do
        section "Installation profiles"
        printf '  1) Desktop Environment\n'
        printf '     For systems that already have a desktop environment (GNOME, XFCE, KDE, etc.).\n'
        printf '     Installs the Noctalia core plus extra applications such as browsers, media players and other software.\n\n'
        printf '  2) Desktop Minimal\n'
        printf '     Also for systems that already have a desktop environment.\n'
        printf '     Installs only the Noctalia core, without the extra application collection.\n\n'
        printf '  3) Complete Install\n'
        printf '     For systems without a graphical interface; especially designed for a headless Debian installation.\n'
        printf '     Installs the complete desktop stack and application collection.\n\n'
        printf '  4) Manual Install\n'
        printf '     Choose individual sections and packages interactively.\n'
        printf '  0) Exit\n\n'
        read -r -p "Choose an option [0-4]: " choice
        case "$choice" in
            1) INSTALL_PROFILE=desktop; return 0 ;;
            2) INSTALL_PROFILE=minimal; return 0 ;;
            3) INSTALL_PROFILE=complete; return 0 ;;
            4) INSTALL_PROFILE=manual; return 0 ;;
            0) info "Exiting without installing."; exit 0 ;;
            *) warn "Invalid selection. Please choose an option from 0 to 4." ;;
        esac
    done
}

reboot_offer() {
    local answer
    (( REBOOT_DISABLED )) && { info "Automatic reboot disabled (--no-reboot)."; return 0; }
    if (( REBOOT_REQUESTED )); then
        warn "Reboot requested by --reboot."
        reboot
        return $?
    fi
    if (( INTERACTIVE )); then
        read -r -p "Installation is finished. Reboot now to apply all system changes? [Y/n] " answer
        if [[ -z "$answer" || "$answer" =~ ^[Yy]$ ]]; then
            reboot
        else
            info "Reboot skipped. You can reboot later to apply all changes."
        fi
    else
        info "Installation is finished. Rebooting now (use --no-reboot to disable this)."
        reboot
        return $?
    fi
}

run_selected_profile() {
    prepare_installation
    case "$INSTALL_PROFILE" in
        desktop)
            install_desktop_extras
            ;;
        minimal)
            install_core
            ;;
        complete)
            install_complete
            ;;
        manual)
            if (( INTERACTIVE )); then manual_install
            else install_complete
            fi
            ;;
        *) error "Unknown installation profile: $INSTALL_PROFILE"; return 2 ;;
    esac
    configure_plymouth
    system_customizations
    show_summary
    reboot_offer
}

if [[ "$CLI_PROFILE" == menu ]]; then
    main_menu
else
    INSTALL_PROFILE="$CLI_PROFILE"
fi
run_selected_profile

