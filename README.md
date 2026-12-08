# Noctalia + Umbriel Installation Script

An interactive and automated Bash installer for a Noctalia-based Wayland desktop, centered on **Noctalia Shell**, **Umbriel**, and the Umbriel desktop portal integration.

The script includes its own Debian and Ubuntu package selections, so the installer is self-contained.

## Disclaimer

This is sort of an **opinionated installation helper** that automates a set of system changes based on the author's preferences and assumptions. It is provided as-is and should be used with care. Review the script before running it, make sure you understand the changes it will perform, and keep suitable backups of important data and configuration files.

Use of this script is at your own risk. The author is not responsible for failed installations, data loss, system damage, package or repository conflicts, or any other issues resulting from its use.

## Supported systems

The installer identifies the distribution through `/etc/os-release` and marks these targets as supported:

- Debian **Forky**
- Debian **Sid**
- Ubuntu **26.04 (Resolute)**
- Ubuntu **26.10 (Stonking)**

On other distributions or releases, the script displays a warning and asks whether to continue. Package names and repository compatibility are not guaranteed on unsupported systems.

The Noctalia APT repository documents `amd64` and `arm64`. The script warns when another architecture is detected, but does not stop solely because of that warning.

## Requirements and privileges

- Bash
- An APT-based Debian or Ubuntu system
- `sudo` when the script is not started as root
- An internet connection for repository setup, package installation, and optional downloads

When launched as a regular user, the script obtains administrative privileges with `sudo -v` and re-executes itself as root. The invoking user is retained as `TARGET_USER`; its home directory is used for user-specific files and commands. If the script is started directly as root without `SUDO_USER`, the target user and home become `root` and `/root`.

The essential prerequisite packages are installed automatically after a profile has been selected:

- `wget`
- `curl`
- `git`
- `gpg`
- `rsync`
- `xvfb`

The script does not perform repository setup or package installation if the user exits from the main menu.

## Quick start

The recommended installation method downloads the installer from the project's GitHub repository and pipes it directly to Bash:

```bash
curl -fsSL https://raw.githubusercontent.com/GERALTdTATUI/debian-noctalia-shell-installation-script/main/install.sh | bash
```
This method calls the script to run an interactive menu guiding the user through all the installation profiles and settings.


## Other ways to use the script

With no profile argument, the interactive main menu is shown. To start a specific profile automatically, pass its option to Bash:

```bash
curl -fsSL https://raw.githubusercontent.com/GERALTdTATUI/debian-noctalia-shell-installation-script/main/install.sh | bash -s -- --desktop
curl -fsSL https://raw.githubusercontent.com/GERALTdTATUI/debian-noctalia-shell-installation-script/main/install.sh | bash -s -- --minimal
curl -fsSL https://raw.githubusercontent.com/GERALTdTATUI/debian-noctalia-shell-installation-script/main/install.sh | bash -s -- --complete
```

`--manual` without `--interactive` is an alias for an automatic Complete installation:

```bash
curl -fsSL https://raw.githubusercontent.com/GERALTdTATUI/debian-noctalia-shell-installation-script/main/install.sh | bash -s -- --manual
```

To open the manual section and package selector, use:

```bash
curl -fsSL https://raw.githubusercontent.com/GERALTdTATUI/debian-noctalia-shell-installation-script/main/install.sh | bash -s -- --manual --interactive
```

You can also clone the complete repository with GitHub CLI if you want to inspect or modify the project locally:

```bash
gh repo clone GERALTdTATUI/debian-noctalia-shell-installation-script
cd debian-noctalia-shell-installation-script
bash install.sh
```

**Security note:** piping a remote script directly to Bash executes the downloaded code. Review the installer first if you want to inspect what it does before running it.

## Installation profiles

### Desktop Environment (`--desktop`)

For a computer that **already has a desktop environment**, such as GNOME, XFCE, or KDE Plasma. It adds the Noctalia core and a broad collection of optional applications and integrations. It is not intended to build a complete graphical system from a headless installation.

The core is installed first: Umbriel, Noctalia Shell, and XDG desktop portal integration (including the Umbriel portal). The following groups are then offered in interactive mode, or installed using their built-in selections in automatic mode:

- Desktop security: `pkexec`, `polkitd`, `gnome-keyring`.
- GTK integration: `libgtk-3-0`, `libgtk-4-1`, `adwaita-icon-theme`, `adwaita-icon-theme-legacy` on Debian; Ubuntu uses `libgtk-3-0t64` instead of `libgtk-3-0`.
- Qt 6 integration: `plasma-integration`, `qt6-gtk-platformtheme`, `qtwayland5`, `qt6-wayland`, `adwaita-qt`, `adwaita-qt6`.
- Software managers: `flatpak`, `fuse`, `fuse3` on Debian; `flatpak`, `fuse3`, `libfuse2t64` on Ubuntu.
- Software stores: `plasma-discover`, `plasma-discover-backend-flatpak`.
- Software extras: see the complete package inventory below.
- Flatpak applications: the complete Flathub application list below.
- Extra Applications & Installers: Umbrielmod, Nextcloud Office, Steam, and VSCodium.
- Nautilus extensions: Open Any Terminal and Collision extensions. Each is skipped unless Nautilus is already installed.

The Desktop profile does not install the display manager, firmware groups, boot splash, AppImages, or Debian-only extras.

### Desktop Minimal (`--minimal`)

Also intended for a system that **already has a desktop environment**. It installs only the Noctalia core components and does not install the general collection of additional applications.

The core includes Umbriel, Noctalia Shell, and the desktop portal integration. Umbrielmod is also run as the only extra installer in this profile. It does not install the security, GTK, Qt, software manager/store, general software, Flatpak, AppImage, or Nautilus extension collections.

### Complete Install (`--complete`)

Designed for a system **without a graphical interface**, especially a headless Debian installation. It processes the full stack: firmware and network/graphics tools, Plymouth, Noctalia Greeter, Umbriel and Noctalia Shell, desktop integrations, software managers and stores, APT extras, Flatpaks, AppImages, extra installers, Nautilus extensions, and Debian-only extras (on Debian).

In automatic mode, all enabled groups are processed using the built-in selections. Use `--interactive` to be asked about optional group selections. The built-in general firmware and AppImage arrays are currently empty, so those groups have no active default entries.

### Manual Install (`--manual`)

There are two modes:

- `--manual`: performs an automatic installation equivalent to `--complete`.
- `--manual --interactive`: opens the manual section/package picker. Each available section displays its entries and lets the user install all entries, select entries individually, or skip the section.

The manual picker covers essential packages, firmware, boot splash, display manager, compositor, shell, desktop integrations, software managers and stores, software extras, Flatpaks, AppImages, extra application installers, Nautilus extensions, and Debian-only extras.

## Built-in package and application inventory

The lists below describe the built-in selections in the current script. Actual package names differ slightly between Debian and Ubuntu where the distributions use different package names. Optional groups can be declined in interactive mode or disabled with their corresponding `--without-GROUP` switch. The essential prerequisites are always installed after profile selection.

### Essential prerequisites (all profiles)

- `wget`, `curl`, `git`, `gpg`, `rsync`, `xvfb`

### Core desktop packages (Desktop, Minimal, Complete)

| Component | Debian and Ubuntu package entries |
|---|---|
| Window compositor | `umbriel` |
| Desktop shell | `noctalia` |
| Desktop portal | `xdg-desktop-portal`, `xdg-desktop-portal-gtk`, `xdg-desktop-portal-umbriel` |

### Desktop integration packages (shared by Desktop and Complete)

These packages provide integration with existing desktop applications and services. They are installed by both the Desktop and Complete profiles.

| Group | Debian | Ubuntu |
|---|---|---|
| Security integration | `pkexec`, `polkitd`, `gnome-keyring` | `pkexec`, `polkitd`, `gnome-keyring` |
| GTK integration | `libgtk-3-0`, `libgtk-4-1`, `adwaita-icon-theme`, `adwaita-icon-theme-legacy` | `libgtk-3-0t64`, `libgtk-4-1`, `adwaita-icon-theme`, `adwaita-icon-theme-legacy` |
| Qt 6 integration | `plasma-integration`, `qt6-gtk-platformtheme`, `qtwayland5`, `qt6-wayland`, `adwaita-qt`, `adwaita-qt6` | Same package names |
| Software managers | `flatpak`, `fuse`, `fuse3` | `flatpak`, `fuse3`, `libfuse2t64` |
| Software stores | `plasma-discover`, `plasma-discover-backend-flatpak` | Same package names |

### Complete profile system groups

The Complete profile adds the system-level components needed to turn a minimal installation into a full Noctalia-based desktop environment.

| Group | Debian | Ubuntu |
|---|---|---|
| General firmware | No active default packages | No active default packages |
| Network and Bluetooth | `network-manager`, `bluetooth`, `rfkill`, `bluez`, `bluez-tools` | `network-manager`, `bluetooth`, `rfkill`, `bluez`, `bluez-tools` |
| Graphics stack | `libglx-mesa0`, `libegl-mesa0`, `libgbm1`, `mesa-vulkan-drivers`, `mesa-va-drivers`, `mesa-vdpau-drivers`, `libegl1` | `libglx-mesa0`, `libegl-mesa0`, `libgbm1`, `mesa-vulkan-drivers`, `mesa-libgallium`, `libegl1` |
| Boot splash | `plymouth`, `plymouth-themes` | `plymouth`, `plymouth-themes` |
| Display manager | `noctalia-greeter` | `noctalia-greeter` |

### Software extras (Desktop and Complete)

The built-in software extras are:

`alacritty`, `luciole`, `file-roller`, `resources`, `bat`, `eza`, `sshfs`, `fastfetch`, `htop`, `iperf3`, `docker.io`, `gnome-boxes`, `gnome-disk-utility`, `timeshift`, `wayland-protocols`, `7zip`, `distrobox`, `exfatprogs`, `ffmpeg`, `gamemode`, `gnome-text-editor`, `xz-utils`, `xfsprogs`, `xdg-utils`, `unrar`, `unzip`, `ttf-mscorefonts-installer`, `traceroute`, `showtime`, `seahorse`, `remmina`, and `ntfs-3g`.

Ubuntu uses `docker-compose-v2` as the Docker Compose package; Debian uses `docker-compose`. The Ubuntu list also includes `libgtk-3-0t64` in place of Debian's `libgtk-3-0` in the GTK group. `luciole` is provided by the Noctalia repository. Some packages require repository components enabled by the script (for example, Ubuntu `unrar` and `ttf-mscorefonts-installer` require `multiverse`).

The `software_extras_without_recommends` list is currently empty by default. It is retained as a selectable group for packages intentionally installed with APT's `--no-install-recommends` behavior.

### Flatpak applications (Desktop and Complete)

The built-in Flathub application IDs are:

- `app.zen_browser.zen` — Zen Browser
- `org.chromium.Chromium` — Chromium
- `com.discordapp.Discord` — Discord
- `com.github.tchx84.Flatseal` — Flatseal
- `com.github.wwmm.easyeffects` — EasyEffects
- `com.heroicgameslauncher.hgl` — Heroic Games Launcher
- `com.moonlight_stream.Moonlight` — Moonlight
- `com.ranfdev.DistroShelf` — DistroShelf
- `com.rtosta.zapzap` — ZapZap
- `com.unicornsonlsd.finamp` — Finamp
- `com.vysp3r.ProtonPlus` — ProtonPlus
- `dev.geopjr.Collision` — Collision
- `io.anytype.anytype` — Anytype
- `io.github.radiolamp.mangojuice` — MangoJuice
- `org.angryip.ipscan` — Angry IP Scanner
- `org.gnome.Decibels` — Decibels
- `org.gnome.Snapshot` — Snapshot
- `org.localsend.localsend_app` — LocalSend
- `org.pipewire.Helvum` — Helvum
- `org.pvermeer.WebAppHub` — WebAppHub
- `org.qbittorrent.qBittorrent` — qBittorrent

### Extra application installers (Complete and Manual; Umbrielmod also in Minimal)

- **Umbrielmod** — GUI configuration tool for Umbriel.
- **Nextcloud Office** — Desktop Editors installer.
- **Steam** — Steam `.deb` installer.
- **VSCodium** — configures its APT repository and installs `codium`.

The Desktop profile includes this extra-installer group. The Minimal profile invokes only Umbrielmod from it. The Complete profile processes all four entries.

### Nautilus extensions (Desktop and Complete)

- **Open Any Terminal** (`nautilus-any-terminal`)
- **Collision Nautilus extension** (`nautilus-collision-extension`)

These installers do not install Nautilus themselves. They run only if Nautilus is already installed (kept as a legacy function since luciole is the new recommend file explorer of this script, but those already using nautilus can add this QOL extensions).

### Debian-only extras (Complete and Manual)

- `libfuse2t64` — optional FUSE compatibility package; the script's Debian-specific installer is restricted to Debian `amd64`.

### AppImages

The AppImage group is available in Complete and Manual, but the built-in `appimages` array currently contains no active URLs. No AppImages are installed by default.

## Command-line options

Run `./install.sh --help` for the built-in usage summary.

### Profile selection

| Option | Description |
|---|---|
| `--menu`, `--main-menu` | Show the main profile menu. This is the default when no profile is supplied. |
| `--desktop`, `--install-desktop` | Run the Desktop Environment profile. |
| `--minimal`, `--install-minimal` | Run the Desktop Minimal profile. |
| `--complete`, `--install-complete` | Run the Complete Install profile. |
| `--manual`, `--install-manual` | Run Complete automatically, unless combined with `--interactive`. |
| `--interactive` | Ignore the other group and customization switches and ask the user for the choices. The selected profile is retained. |
| `--help`, `-h` | Display command-line help and exit. |

`--interactive` takes precedence over group and customization switches: those switches are reset and the script asks for the choices again. A profile option still determines which profile's workflow is used. With `--manual --interactive`, the manual section/package picker is shown.

### Application group switches

Use `--with-GROUP` or `--without-GROUP` to enable or disable an application group in an automatic profile. Group names are case-sensitive and use the hyphenated spelling below.

| Group | Contents |
|---|---|
| `window-compositor` | Umbriel window compositor package group |
| `desktop-shell` | Noctalia Shell package group |
| `desktop-portal` | XDG desktop portal packages, including the Umbriel portal |
| `general-firmware` | General firmware packages (currently no active built-in entries) |
| `network-firmware` | NetworkManager, Bluetooth, rfkill, BlueZ, and BlueZ tools |
| `graphics-firmware` | Mesa graphics, Vulkan, and video acceleration packages |
| `boot-splash` | Plymouth and Plymouth themes |
| `display-manager` | Noctalia Greeter |
| `security-integration` | pkexec, polkitd, and GNOME Keyring |
| `gtk-integration` | GTK libraries and Adwaita icon themes |
| `qt-integration` | Qt 6 platform and Adwaita integration packages |
| `software-managers` | Flatpak and FUSE-related packages |
| `software-stores` | Plasma Discover and its Flatpak backend |
| `software-extras` | Additional APT applications and utilities |
| `software-extras-no-recommends` | Optional APT packages installed with `--no-install-recommends` (the built-in list is currently empty) |
| `flatpaks` | Flathub applications |
| `appimages` | configured AppImage URLs (the built-in list is currently empty) |
| `extra-applications` | Umbrielmod, Nextcloud Office, Steam, and VSCodium installers |
| `nautilus-extensions` | Optional Nautilus extensions |
| `debian-extras` | Debian-only extra packages |

Examples:

```bash
# Complete profile without Flatpaks or AppImages
./install.sh --complete --without-flatpaks --without-appimages

# Desktop profile with Flatpaks explicitly enabled
./install.sh --desktop --with-flatpaks

# Minimal profile without the Umbriel compositor package group
./install.sh --minimal --without-window-compositor
```

A group switch only affects profiles that process that group. It does not add a group to a profile that normally omits it. In interactive mode, group switches are ignored and the user is asked again.

### Customization switches

| Option | Description |
|---|---|
| `--home-config=all` | Copy all eligible files from the repository's `home_folder/`, subject to package relations. |
| `--home-config=umbriel` | Copy only `.config/umbriel`, if its associated package is installed. |
| `--home-config=none` | Do not copy the shell configuration. |
| `--wallpapers` | Enable wallpaper download. |
| `--no-wallpapers` | Skip wallpaper download. |
| `--flatpak-theme-access` | Apply the Flatpak filesystem overrides for themes and GTK settings. |
| `--no-flatpak-theme-access` | Do not apply those overrides. |
| `--reboot` | Explicitly request a reboot after installation. |
| `--no-reboot` | Disable the final reboot. |

Automatic installations reboot by default. In interactive mode, the final reboot prompt defaults to **Yes**; pressing Enter accepts it. `--no-reboot` disables the reboot. Since `--interactive` resets customization switches, use the interactive prompt to decide whether to reboot in that mode.

Examples:

```bash
# Complete installation, only copy Umbriel settings, skip wallpapers
./install.sh --complete --home-config=umbriel --no-wallpapers

# Minimal installation without rebooting
./install.sh --minimal --no-reboot

# Automatic Complete installation with all default customizations
./install.sh --complete
```

## Installation workflow

After the profile is selected, the script follows this general sequence:

1. Prepare the system and enable the required distribution repository components.
2. Refresh APT package indexes and install essential prerequisites automatically.
3. Configure the official Noctalia APT repository on supported systems, then refresh package indexes again.
4. Execute the selected profile and its enabled groups.
5. Configure Plymouth when Plymouth was selected for installation.
6. Run post-install customizations: wallpapers, shell configuration, Flatpak theme access, Fastfetch, and Noctalia Greeter synchronization, when applicable.
7. Print the installation summary.
8. Reboot by default, unless rebooting was disabled. Interactive mode asks for confirmation with Yes as the default.

Optional application types such as Flatpaks, AppImages, and custom extra installers are handled separately from APT package groups. Failures are recorded in the final summary so that optional failures do not necessarily prevent the remaining installation steps from being attempted.

## Repository and package management functions

### Distribution repository components

- On Debian Forky/Sid, `enable_debian_components` edits matching official Debian source entries to include `contrib`, `non-free`, and `non-free-firmware`. It supports modern Deb822 `.sources` files and legacy `/etc/apt/sources.list` entries, preserving existing components and creating timestamped backups before modifications.
- On Ubuntu, `enable_ubuntu_components` enables `universe` and `multiverse` in matching `.sources` files and supports legacy one-line sources.
- `map_package_name` translates package names where Ubuntu uses different names, including GTK 3, Docker Compose, FUSE, Mesa video drivers, and Debian firmware package names.

### Noctalia APT repository

`setup_noctalia_repository` downloads and installs the Noctalia archive keyring, then downloads the source definition matching the detected target:

- Debian: `noctalia-unstable.sources`
- Ubuntu 26.04: `noctalia-resolute.sources`
- Ubuntu 26.10: `noctalia-stonking.sources`

The repository is configured only after the profile is selected and the essential download and key-management tools have been installed.

### APT and Flatpak helpers

- `apt_update_once` avoids repeating the same APT index update within a package-installation phase; the tracking state is reset when a new repository is added and indexes need refreshing again.
- `install_apt_group` maps package names, optionally uses `--no-install-recommends`, installs the group noninteractively, and records per-package results.
- `install_flatpak_group` checks that Flatpak is available, adds Flathub if necessary, and attempts each selected application as a system installation.
- `install_appimages` downloads configured AppImage URLs into `$TARGET_HOME/.local/opt/appimages`, marks the files executable, and assigns them to the target user. AppImages are not launched automatically.

## Extra application installers

The `Extra Applications & Installers` group uses dedicated installer functions and a shared dispatcher:

| Entry | Function / behavior |
|---|---|
| Umbrielmod | Runs the upstream install script as `TARGET_USER`, not root, while preserving the target user's home and environment. |
| Nextcloud Office | Downloads the official Desktop Editors `.deb` and installs it through APT. |
| Steam | Downloads the Steam `.deb` installer and installs it through APT. |
| VSCodium | Configures the VSCodium APT signing key and repository, refreshes APT indexes, and installs `codium`. The configured repository is for `amd64` and `arm64`. |

These extra application installers are available in the Complete profile and the Manual picker. The Minimal profile invokes only Umbrielmod from this collection; the Desktop profile does not install the extra-installer collection.

### Nautilus extensions

The Nautilus extension group contains:

- **Open Any Terminal**: installs the packaged Nautilus extension and configures Alacritty as its terminal when the required tools are available.
- **Collision**: installs build dependencies, clones the Collision project, and builds/installs its Nautilus extension.

Each extension checks whether the Nautilus package is installed first. If Nautilus is absent, the extension is skipped rather than installing Nautilus as a side effect.

### Debian-only extra

`libfuse2t64` is offered as a Debian-only extra. The bundled `.deb` installation is limited to Debian `amd64`; other distributions or architectures are skipped.

## Post-install customizations

### Plymouth boot splash

Plymouth is configured only if the `plymouth` package was selected for installation during the current run. Selecting only `plymouth-themes` does not trigger boot configuration.

- Automatic installation selects the `bgrt` theme when it is available.
- Interactive Manual installation lists the installed themes and lets the user choose one. The default selection is `bgrt` when available, otherwise the first listed theme.
- The script adds the `splash` kernel parameter to the quoted `GRUB_CMDLINE_LINUX_DEFAULT` assignment in `/etc/default/grub`, creates a timestamped backup if it changes the file, and runs `update-grub`.
- It applies the selected theme with `plymouth-set-default-theme -R`, which also rebuilds the initramfs.

If Plymouth, the theme utility, the selected theme, or the expected GRUB setting is unavailable, the script reports the issue and records the skipped or failed operation.

### Wallpapers

The default wallpaper repository is:

`https://github.com/dharmx/walls.git`

The default subdirectory is `nord`, and the default destination is:

`$TARGET_HOME/Pictures/Wallpapers`

In interactive mode, the user can change the repository URL, the directory inside the repository, and the destination. The directory is validated as a safe relative path. The script uses Git sparse checkout to retrieve only the requested repository subdirectory, then copies its contents into a correspondingly named folder under the destination. Existing files are merged; in interactive mode, overwriting matching files requires confirmation.

Destination paths beginning with `~` or `~/` are expanded relative to `TARGET_HOME`, rather than being treated as literal directory names.

### Home configuration and dotfiles

The default configuration repository is:

`https://github.com/GERALTdTATUI/debian-noctalia-shell-installation-script.git`

The script retrieves only `home_folder/` using Git sparse checkout. It expects:

- `home_folder/` — the files and directories to be copied into the target user's home.
- `home_folder/package_relation.txt` — package-to-path rules in the format `relative/path -> package1,package2`.

For a mapped path, the script copies it only if at least one of the listed Debian package names is installed. Multiple comma-separated package names are treated as alternatives. Paths without a package relation are not excluded by the relation filter. The relation file itself is not copied into the user's home.

The available copy levels are:

1. **All eligible configurations** — copies the contents of `home_folder/`, excluding mapped paths whose associated packages are not installed.
2. **Umbriel only** — copies only `.config/umbriel`, provided the associated Umbriel package is installed.
3. **None** — leaves the user's configuration files untouched.

Existing files are backed up by `rsync` using a `.noctalia-backup-TIMESTAMP` suffix before matching files are replaced. The default configuration may include the `adw-gtk3` theme, Noctalia settings, and Umbriel settings. The Noctalia settings can apply appearance preferences to GTK, Qt, and KDE applications, which may conflict with existing desktop-environment or application-specific theme choices. The script explains these implications before the interactive selection.

### Flatpak theme access

When Flatpak is installed and the user selects all eligible default configurations, the script can apply user-level Flatpak overrides allowing applications to read:

- `xdg-data/themes` (read-only)
- `xdg-config/gtk-3.0` (read-only)
- `xdg-config/gtk-4.0` (read-only)

These overrides are applied with `flatpak --user override`. They are not applied when the configuration level is Umbriel-only or none.

### Fastfetch in Bash

If the `fastfetch` Debian package is installed, the script can add a guarded Fastfetch startup block to the target user's `.bashrc`. The block runs only in interactive Bash sessions and checks that the `fastfetch` command exists. A marker prevents the block from being appended more than once.

### Noctalia Greeter theme synchronization

The passwordless theme synchronization option is offered only when the `noctalia`, `pkexec`, and `noctalia-greeter` packages are installed. If enabled, the script runs:

```bash
noctalia-greeter passwordless-sync enable "$TARGET_USER"
```

## Installation report and error handling

The script keeps three result lists:

- **Succeeded** — operations completed successfully.
- **Failed** — operations that could not be completed.
- **Skipped** — operations that were disabled, declined, unavailable, or not applicable.

The final summary displays all three lists. The installer attempts to continue through optional failures where it is safe to do so, rather than treating every optional application failure as fatal.

## Project customization

The built-in package arrays are defined in `load_builtin_packages`, separately for Debian and Ubuntu. To change the default application selection, edit the relevant arrays in `install.sh`.

The extra installer dispatchers are centralized in:

- `install_extra_application_items`
- `install_nautilus_extension_items`
- `install_debian_extra_items`

When adding a new custom installer, add its identifier to the appropriate package array and add a matching case to its dispatcher. Add the identifier to the accepted group names and manual picker if it belongs to a new group.

## Main function reference

| Function | Responsibility |
|---|---|
| `show_help` | Prints command-line usage, profiles, group switches, and customization options. |
| `parse_arguments` | Parses profile selection, interactive mode, group toggles, customization levels, and reboot options. |
| `load_builtin_packages` | Defines the default Debian or Ubuntu package arrays. |
| `enable_debian_components` | Enables Debian `contrib`, `non-free`, and `non-free-firmware` components. |
| `enable_ubuntu_components` | Enables Ubuntu `universe` and `multiverse` components. |
| `map_package_name` | Adapts selected package names for Ubuntu. |
| `setup_noctalia_repository` | Installs the Noctalia archive keyring and source definition. |
| `apt_update_once` | Tracks and performs APT index refreshes. |
| `install_apt_group` | Installs an APT package group and records results. |
| `install_flatpak_group` | Configures Flathub and installs Flatpak applications. |
| `install_appimages` | Downloads and prepares AppImage files. |
| `install_local_deb` | Shared download and APT installation helper for local `.deb` packages. |
| `install_nextcloud_office` | Installs Nextcloud Office Desktop Editors. |
| `install_steam` | Installs Steam. |
| `configure_vscodium_repository` / `install_vscodium` | Adds the VSCodium repository and installs VSCodium. |
| `install_nautilus_any_terminal` | Installs and configures the Open Any Terminal Nautilus extension. |
| `install_nautilus_collision` | Builds and installs the Collision Nautilus extension. |
| `install_debian_libfuse2t64` | Installs the Debian-only FUSE compatibility package. |
| `install_umbrielmod` | Runs the Umbrielmod upstream installer as the target user. |
| `install_extra_application_items` | Dispatches selected extra application installers. |
| `install_nautilus_extension_items` | Dispatches selected Nautilus extension installers. |
| `install_debian_extra_items` | Dispatches Debian-only extras. |
| `expand_target_path` | Expands `~`-relative and home-relative customization paths. |
| `run_as_target_user` | Runs a command in the target user's context. |
| `clone_repository_subdirectory` | Uses Git sparse checkout to retrieve a selected repository directory. |
| `add_splash_to_grub` | Adds the `splash` kernel parameter and regenerates GRUB configuration. |
| `list_plymouth_themes` / `configure_plymouth` | Lists and applies the selected Plymouth theme. |
| `install_wallpapers` | Retrieves and copies the selected wallpaper collection. |
| `package_relation_allows_path` | Checks whether a path's associated package is installed. |
| `copy_shell_configuration` | Retrieves and copies the selected home configuration level. |
| `configure_flatpak_theme_access` | Adds user-level Flatpak access to themes and GTK settings. |
| `configure_fastfetch_bashrc` | Adds a guarded Fastfetch block to `.bashrc`. |
| `configure_noctalia_greeter_sync` | Enables Noctalia Greeter passwordless theme synchronization. |
| `system_customizations` | Coordinates all post-install customizations. |
| `install_core_group` / `install_umbriel_core` | Installs the Noctalia core package groups. |
| `install_optional_group` | Applies group enablement and interactive prompts, then dispatches installation. |
| `install_core` | Runs the Minimal profile's core installation and Umbrielmod. |
| `install_desktop_extras` | Runs the Desktop profile's core, integrations, and application groups. |
| `install_complete` | Runs all Complete profile groups. |
| `manual_select_array` / `manual_install` | Implements the manual section and package picker. |
| `prepare_installation` | Installs prerequisites, configures repositories, and refreshes APT. |
| `main_menu` | Displays the profile menu and stores the selected profile. |
| `show_summary` | Prints successful, failed, and skipped operations. |
| `reboot_offer` | Performs or offers the final reboot according to mode and options. |
| `run_selected_profile` | Coordinates preparation, profile execution, customizations, summary, and reboot. |

## Notes

- The script is intended to be run as a whole; individual functions assume that global variables and package arrays have already been initialized.
- Package installation and repository modification require administrative privileges.
- Wallpaper and home-configuration downloads require Git and network access; these prerequisites are included in the essential package group.
- Review the package arrays and repository URLs before deploying the installer on multiple machines.

## 🙏 Credits & Acknowledgments

This project relies on the work of several open-source developers and maintainers:

* **[Noctalia](https://noctalia.dev)**: For developing the native Wayland desktop ecosystem (`Noctalia Shell`, `Umbriel` compositor, `Noctalia Greeter`, and `Luciole` file manager) that powers this setup.
* **[dMopp](https://github.com/dMopp/umbrielmod.git)**: For `Umbrielmod`, the GUI configuration tool for customizing the Umbriel compositor.
* **[Pop-os](https://github.com/pop-os/adw-gtk3.git)**: For `adw-gtk3`, the theme files needed to apply noctalia customizations for gtk applications.
* **[dharmx](https://github.com/dharmx/walls.git)**: For curating and sharing the Nord wallpaper collection used by the wallpaper helper function.
* **[kem-a](https://github.com/kem-a/AppManager.git)**: For `AppManager`, used to automate AppImage installation and desktop integration.
* **[bcorrigan](https://github.com/bcorrigan/mime-tui.git)**: For `mime-tui`, the terminal-based MIME type management utility.
* **[VSCodium](https://github.com/VSCodium/vscodium.git)**: For maintaining the Debian/RPM repository used to install VSCodium.
* **[Stunkymonkey](https://github.com/Stunkymonkey/nautilus-open-any-terminal.git)**: For the `nautilus-open-any-terminal` extension included as an optional script.
* **[GeopJr](https://github.com/GeopJr/Collision.git)**: For `Collision` (installed via Flatpak) and its optional Nautilus hash-checking extension.
* **[yannmasoch](https://github.com/yannmasoch/nautilus-my-computer.git)**: For the `nautilus-my-computer` extension referenced in `packages.list`.

## License

This project is licensed under the **MIT License**. See the `LICENSE` file for the full license text.
