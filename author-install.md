# Debian Noctalia Shell DE Installer

> **⚠️ Disclaimer**  
> This script was designed specifically for a **clean, minimal installation of Debian (`forky` or `sid`) without a graphical user interface (headless/CLI only)**.  
> All architectural decisions, configurations, and packages declared in this repository reflect **my personal preferences and workflow**—this is **not** a standardized or universal installation. For a cleaner, more system-agnostic setup, I plan to build a generalized script on the `main` branch in the future.

An automated Bash post-installation and provisioning suite that transforms a fresh, terminal-only Debian (`forky` / `sid`) system into a complete desktop environment centered around **Noctalia Shell**, complete with firmware, multi-format package managers (APT, Flatpak, AppImage), custom applications, and pre-configured dotfiles.

## 📋 Overview

This project automates the entire post-install workflow—from enabling `contrib` and `non-free` repositories and configuring BIOS-logo boot splashes to installing the Noctalia Desktop Environment, Flatpak/AppImage ecosystems, and third-party software.

### Project Structure

```text
.
├── install.sh                  # Main automated installation script
├── packages.list               # Package arrays, Flatpak IDs, AppImage URLs, and custom commands
├── test-functions.sh           # Interactive CLI test runner for individual installer functions
├── home_folder/                # Default user dotfiles & configs copied to \$HOME
└── extra_install_scripts/      # Modular installers executed automatically at the end of setup
    ├── libfuse2t64.sh                       # Installs legacy libfuse2t64 (.deb) for AppImage support
    ├── mime-tui.sh                          # Clones and compiles mime-tui via Cargo
    ├── nextcloud-office.sh                  # Installs Nextcloud Office Desktop Editors (.deb)
    ├── steam.sh                             # Installs the official Steam launcher (.deb)
    ├── vscodium.sh                          # Configures the VSCodium APT repo and installs codium
    ├── nautilus-any-terminal.sh.off         # [Disabled] Nautilus terminal extension (Alacritty)
    └── nautilus-collision-extension.sh.off  # [Disabled] Nautilus hash-checking extension (Collision)
```

## ✨ Features

* **Repository & System Updates**: Automatically enables `contrib`, `non-free`, and `non-free-firmware` components (supporting both legacy `sources.list` and `deb822` `.sources` formats) and performs a full system upgrade.
* **Hardware & Firmware Provisioning**: Installs network and graphics (Mesa/Vulkan/VAAPI) firmware packages while safely backing up `/etc/network/interfaces` to `/etc/network/interfaces.bak`.
* **Seamless Boot Splash**: Configures GRUB (`quiet splash`) and sets Plymouth to the `bgrt` theme to preserve your motherboard/BIOS logo during boot.
* **Noctalia Desktop Environment**: Adds the official Noctalia APT repository (`pkg.noctalia.dev`), installs the full Noctalia stack (`noctalia`, `noctalia-greeter`, `umbriel`, `luciole`, `xdg-desktop-portal-umbriel`), security/portal integrations, GTK/QT6 platform packages, and enables passwordless greeter sync.
* **Unified App Ecosystem**:
  * **APT**: Installs essential CLI utilities, Plasma Discover, and extra desktop/system tools defined in `packages.list`.
  * **Flatpak**: Configures the Flathub remote system-wide and installs curated Flatpak apps (Zen Browser, Heroic, Moonlight, EasyEffects, LocalSend, ProtonPlus, etc.).
  * **AppImage & Custom Installers**: Installs `AppManager` (via `xvfb-run`) for AppImage integration and runs custom setup commands such as `Umbrielmod`.
* **Modular Extra Scripts**: Executes every active `.sh` script inside `extra_install_scripts/`. Scripts ending in `.off` are ignored by default.
* **User Session & Dotfiles**: Deploys default configurations from `home_folder/` to `$HOME`, grants Flatpak read-only overrides for GTK/icon themes, and adds `fastfetch` to `~/.bashrc`.
* **Interactive Function Tester**: Includes `test-functions.sh` to run and debug individual setup steps safely with confirmation prompts.

## 🚀 Getting Started

### Prerequisites

* **OS**: A clean, minimal installation of **Debian Testing (`forky`)** or **Unstable (`sid`)** with no pre-installed Desktop Environment.
* **Privileges**: A regular user account with `sudo` access (do **not** run `install.sh` directly as `root`).
* **Tools & Network**: `git` installed and an active internet connection.

### Installation

1. **Clone the repository and enter the project directory:**
   ```bash
   git clone https://github.com
   cd debian-noctalia-shell-installation-script
   ```

2. **Customize your packages (Optional):**
   Edit `packages.list` to modify the arrays (`essential`, `general_firmware`, `desktop_shell`, `flatpaks`, `appimages`, `installed_through_command`, etc.) to better fit your setup.

3. **Extra scripts (Optional):**
   You can create custom script to run at end of the installation process, just put them on the `extra_install_scripts` folder. One way to disable one of theese scripts from being executed - apart from removing the file - is by changin the extension from `.sh` to something else, like the following:
   ```bash
   mv extra_install_scripts/nautilus-any-terminal.sh.off extra_install_scripts/nautilus-any-terminal.sh
   ```
   To disable any active script, append `.off` to its filename.

4. **Make the scripts executable and start the installer:**
   ```bash
   chmod +x install.sh test-functions.sh extra_install_scripts/*.sh
   ./install.sh
   ```
   > **Note:** Upon completion, the script cleans up temporary files and automatically reboots the system after a 5-second countdown.

## 📚 Configuration & Documentation

All desktop environment configurations follow the official **Noctalia** project standards. For customizing keybinds, layouts, theming, or greeter behavior, refer to the official documentation:

* **Desktop Shell**: [Noctalia Shell Documentation](https://noctalia.dev)
* **Display Manager / Greeter**: [Noctalia Greeter Documentation](https://noctalia.dev)
* **Wayland Compositor**: [Umbriel Documentation](https://noctalia.dev)

## 🧪 Interactive Testing

If you want to test or re-run specific stages without executing the full installation, use the interactive test runner:

```bash
./test-functions.sh
```

This menu lets you individually trigger any of the 19 setup routines (such as `enable_nonfree_repos`, `install_de_shell`, `install_flathub`, or `extra_install_scripts/`) with explicit `YES` confirmation prompts before modifying your system.

## ⚠️ Important Notes

* **Root Execution Check**: `install.sh` intentionally exits if executed with `sudo` or as `root` (`$EUID -eq 0`), as user-level paths (`$HOME`, Flatpak user overrides, and `noctalia-greeter` user sync) depend on your regular user context.
* **Wallpapers Helper**: `install.sh` includes a `download_wallpapers` function (which sparse-clones Nord wallpapers into `~/Pictures/Wallpapers`). While not called in the default main execution flow, it can be triggered via option `11` in `./test-functions.sh`.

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
