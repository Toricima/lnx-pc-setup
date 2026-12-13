#!/usr/bin/env bash
# CachyOS fresh-install setup: pick what you want in a TUI, then install.
# Run from any shell (fish included) with:  bash ~/pc-setup/setup.sh
#
#   bash setup.sh              interactive: pick groups in a TUI (nothing preselected)
#   bash setup.sh --all        non-interactive: install everything
#   bash setup.sh --dry-run    print what a full (--all) run would do, install nothing
#   bash setup.sh --all --dry-run  same plan (the flags combine)
#
# sudo asks for the password ONCE at the start; a background refresher keeps
# the timestamp alive through long AUR builds. Because of that, this script
# must run in a real terminal - from an agent shell without a TTY, use --all.
set -euo pipefail

ALL=0
DRY=0
for arg in "$@"; do
    case "$arg" in
        --all)     ALL=1 ;;
        --dry-run) DRY=1 ;;
        -h|--help) sed -n '3,9p' "$0"; exit 0 ;;
        *) echo "unknown argument: $arg (see --help)" >&2; exit 2 ;;
    esac
done

step()  { printf '\n\033[1;34m==>\033[0m %s\n' "$*"; }
msg()   { printf '    %s\n' "$*"; }
die()   { printf '\033[1;31merror:\033[0m %s\n' "$*" >&2; exit 1; }
sel()   { [ -n "${SEL[$1]:-}" ]; }

INTERACTIVE=0
if [ -t 0 ] && [ "$ALL" -eq 0 ]; then
    INTERACTIVE=1
elif [ "$ALL" -eq 0 ] && [ "$DRY" -eq 0 ]; then
    die "no terminal attached. Run me from a real terminal, or use 'bash setup.sh --all' for the non-interactive everything-install. (sudo cannot ask for its password without a terminal - this requirement is what derailed previous runs.)"
fi

# --- Package groups -----------------------------------------------------------
# id | TUI label | description | repo packages | AUR packages
GROUP_IDS=(base storage gaming chat media audio office secrets snapshots cloud mail zsa ide-clion ide-rustrover ide-pycharm vibe)

group_label() {
    case "$1" in
        base)        echo "core CLI tools" ;;
        storage)     echo "NTFS + Proton Drive plumbing" ;;
        gaming)      echo "Steam + gaming stack" ;;
        chat)        echo "Discord" ;;
        media)       echo "Blender + Godot" ;;
        audio)       echo "PipeWire audio tools" ;;
        office)      echo "LibreOffice + fonts" ;;
        secrets)     echo "KeePassXC" ;;
        snapshots)   echo "btrfs snapshots + rollback" ;;
        cloud)       echo "OneDrive sync client" ;;
        mail)        echo "Proton Mail Bridge" ;;
        zsa)         echo "ZSA keyboard (Keymapp + udev)" ;;
        ide-clion)   echo "JetBrains CLion (AUR, ~1.9 GB)" ;;
        ide-rustrover) echo "JetBrains RustRover (AUR, ~1.4 GB)" ;;
        ide-pycharm) echo "JetBrains PyCharm full (AUR, ~1.3 GB)" ;;
        vibe)        echo "Mistral Vibe CLI" ;;
    esac
}

group_repo() {
    case "$1" in
        base)      echo "base-devel git curl wget unzip jq 7zip pacman-contrib btop fastfetch" ;;
        storage)   echo "ntfs-3g fuse3 rclone" ;;
        gaming)    echo "steam mangohud lib32-mangohud goverlay protontricks gamemode lib32-gamemode" ;;
        chat)      echo "discord" ;;
        media)     echo "blender godot" ;;
        audio)     echo "qpwgraph pavucontrol easyeffects" ;;
        office)    echo "libreoffice-fresh ttf-liberation noto-fonts" ;;
        secrets)   echo "keepassxc" ;;
        snapshots) echo "snapper btrfs-assistant" ;;
        cloud)     echo "" ;;
        mail)      echo "" ;;
        zsa)       echo "" ;;
        ide-*)     echo "" ;;
        vibe)      echo "" ;;
    esac
}

group_aur() {
    case "$1" in
        snapshots) echo "grub-btrfs-git" ;;
        gaming)    echo "protonup-qt" ;;
        audio)     echo "alsa-scarlett-gui" ;;
        cloud)     echo "onedrive-abraunegg" ;;
        mail)      echo "protonmail-bridge" ;;
        zsa)       echo "zsa-keymapp-bin" ;;
        ide-clion)     echo "clion" ;;
        ide-rustrover) echo "rustrover" ;;
        ide-pycharm)   echo "pycharm" ;;
        base|storage|chat|media|office|secrets|vibe) echo "" ;;
    esac
}

# --- Selection ----------------------------------------------------------------
declare -A SEL=()
if [ "$ALL" -eq 1 ] || [ "$DRY" -eq 1 ]; then
    for id in "${GROUP_IDS[@]}"; do SEL[$id]=1; done       # --all: everything; --dry-run: the full plan
else
    step "Checking sudo"
    sudo -v || die "sudo is required"
    msg "password cached; a background refresher keeps it alive for the rest of the run"
    ( while true; do sudo -n true || exit; sleep 60; done ) &
    SUDO_KEEPALIVE=$!
    trap 'kill "$SUDO_KEEPALIVE" 2>/dev/null || true' EXIT

    if ! command -v gum >/dev/null 2>&1; then
        step "Installing gum (the TUI used below)"
        sudo pacman -S --noconfirm --needed gum
    fi

    step "Pick what to install"
    msg "space toggles, 'a' selects/deselects every row, enter accepts."
    msg "Nothing is preselected - pick groups, or 'all' to install every group."
    options=("all  -  (select all) every package group below")
    for id in "${GROUP_IDS[@]}"; do options+=("$id  -  $(group_label "$id")"); done
    # gum 2.x: multi-select is --no-limit (no --multi); nothing preselected on purpose
    # shellcheck disable=SC2207
    chosen=($(gum choose --no-limit --height 21 "${options[@]}" | awk '{print $1}'))
    [ ${#chosen[@]} -gt 0 ] || die "nothing selected - exiting"
    for id in "${chosen[@]}"; do SEL[$id]=1; done
    if sel all; then
        SEL=()
        for id in "${GROUP_IDS[@]}"; do SEL[$id]=1; done
    fi

    plan_repo=$(for id in "${!SEL[@]}"; do group_repo "$id"; done | tr ' ' '\n' | sed '/^$/d' | sort -u | tr '\n' ' ')
    plan_aur=$(for id in "${!SEL[@]}"; do group_aur "$id"; done | tr ' ' '\n' | sed '/^$/d' | sort -u | tr '\n' ' ')
    gum confirm "Install these repo packages: ${plan_repo:-none} / AUR packages: ${plan_aur:-none}?" || die "aborted"
fi

repo_pkgs=$(for id in "${!SEL[@]}"; do group_repo "$id"; done | tr ' ' '\n' | sed '/^$/d' | sort -u)
aur_pkgs=$(for id in "${!SEL[@]}"; do group_aur "$id"; done | tr ' ' '\n' | sed '/^$/d' | sort -u)

if [ "$DRY" -eq 1 ]; then
    step "Dry run (the full --all plan) - nothing below would execute"
    for id in "${GROUP_IDS[@]}"; do
        if sel "$id"; then
            printf '  [x] %-14s %s\n' "$id" "$(group_label "$id")"
        else
            printf '  [ ] %-14s %s\n' "$id" "$(group_label "$id")"
        fi
    done
    msg "repo packages: $(echo "$repo_pkgs" | tr '\n' ' ')|| none"
    msg "AUR packages:  $(echo "$aur_pkgs" | tr '\n' ' ')|| none"
    sel gaming && msg "would enable multilib in /etc/pacman.conf for Steam/lib32"
    sel cloud   && msg "would configure onedrive (interactive Microsoft sign-in) and enable the sync service"
    sel zsa     && msg "would install 50-zsa.rules (/etc/udev/rules.d/) and add you to the plugdev group"
    sel snapshots && msg "would configure snapper + grub-btrfsd (only if root is btrfs)"
    sel vibe    && msg "would run the Vibe installer: curl -LsSf https://mistral.ai/vibe/install.sh | bash"
    msg "always: pacman -Syu, paccache.timer"
    exit 0
fi

# --- 1. multilib (Steam + lib32) ----------------------------------------------
if sel gaming; then
    step "Checking multilib repo (needed for Steam and lib32 packages)"
    if ! grep -q '^\[multilib\]' /etc/pacman.conf; then
        sudo sed -i '/^#\[multilib\]/,/^$/ s/^#//' /etc/pacman.conf
        echo "multilib enabled in /etc/pacman.conf"
    else
        echo "multilib already enabled"
    fi
fi

# --- 2. System update + repo packages -----------------------------------------
step "Updating system"
sudo pacman -Syu --noconfirm

if [ -n "$repo_pkgs" ]; then
    step "Installing repo packages"
    # shellcheck disable=SC2086
    sudo pacman -S --noconfirm --needed $repo_pkgs
fi

# --- 3. yay-bin (AUR helper) --------------------------------------------------
step "Installing yay-bin from the AUR"
if ! command -v yay >/dev/null 2>&1; then
    build_dir="$(mktemp -d)"
    git clone https://aur.archlinux.org/yay-bin.git "$build_dir/yay-bin"
    (cd "$build_dir/yay-bin" && makepkg -si --noconfirm --needed)
    rm -rf "$build_dir"
    echo "yay installed: $(yay --version)"
else
    echo "yay already installed: $(yay --version)"
fi

if [ -n "$aur_pkgs" ]; then
    step "Installing AUR packages"
    msg "yay may ask about '(Build Files Exist)' - that means cached builds from"
    msg "an earlier run; press Enter to reuse them. Enter your password if asked."
    # shellcheck disable=SC2086
    yay -S --noconfirm --needed $aur_pkgs
fi

# --- 4. OneDrive ---------------------------------------------------------------
if sel cloud; then
    step "Configuring OneDrive (syncs to ~/one-drive)"
    mkdir -p ~/.config/onedrive ~/one-drive
    if [ ! -f ~/.config/onedrive/config ]; then
        cat > ~/.config/onedrive/config <<'EOF'
# Sync the whole OneDrive into ~/one-drive
sync_dir = "~/one-drive"
skip_symlinks = "true"
EOF
    fi
    if [ ! -f ~/.config/onedrive/refresh_token ]; then
        echo "Authorizing OneDrive: a URL will be printed - open it in a browser,"
        echo "sign in, then paste the redirected URL back here."
        onedrive
    fi
    systemctl --user enable --now onedrive.service
    echo "OneDrive service enabled; the first sync runs in the background and can take a while."
fi

# --- 5. ZSA keyboard udev rules -------------------------------------------------
if sel zsa; then
    step "ZSA keyboard udev rules (needed for Keymapp to flash)"
    sudo tee /etc/udev/rules.d/50-zsa.rules >/dev/null <<'EOF'
# ZSA keyboards (Moonlander, Voyager, ErgoDox EZ, Planck EZ) - Keymapp/Oryx flashing
KERNEL=="hidraw*", ATTRS{idVendor}=="3297", MODE="0664", GROUP="plugdev"
SUBSYSTEM=="usb", ATTRS{idVendor}=="3297", MODE="0664", GROUP="plugdev"
# Teensy boards used by some ZSA firmwares
KERNEL=="hidraw*", ATTRS{idVendor}=="16c0", MODE="0664", GROUP="plugdev"
EOF
    sudo usermod -aG plugdev "$USER"
    sudo udevadm control --reload-rules
    sudo udevadm trigger
    echo "udev rules installed. Log out and back in (or reboot) so the plugdev"
    echo "group applies, then replug the keyboard and launch Keymapp."
fi

# --- 6. btrfs snapshots ----------------------------------------------------------
if sel snapshots; then
    step "Btrfs snapshots (snapper + grub-btrfs)"
    if [ "$(stat -f -c %T /)" = "btrfs" ]; then
        sudo snapper -c root create-config / 2>/dev/null || echo "snapper root config already exists"
        sudo systemctl enable --now snapper-timeline.timer snapper-cleanup.timer
        sudo systemctl enable --now grub-btrfsd.service
        echo "Hourly snapshots of / enabled; snapshots appear in the GRUB menu at boot."
        echo "(GRUB bootloader required - skipped automatically on systemd-boot setups.)"
    else
        echo "Root is not btrfs - skipping snapshots."
    fi
fi

# --- 7. Vibe -------------------------------------------------------------------
if sel vibe; then
    step "Installing Vibe"
    if ! command -v vibe >/dev/null 2>&1; then
        curl -LsSf https://mistral.ai/vibe/install.sh | bash
    else
        echo "vibe already installed: $(vibe --version)"
    fi
    echo "If 'vibe' is not found afterwards, restart your shell or add the"
    echo "directory shown by the installer to your PATH."
fi

# --- 8. Housekeeping -------------------------------------------------------------
step "Housekeeping"
sudo systemctl enable --now paccache.timer
echo "paccache.timer enabled (package cache keeps only the last 3 versions)."

# --- Done ------------------------------------------------------------------------
step "Done"
echo "Left out of this run (run manually if wanted):"
sel storage || echo "  - rclone/Proton Drive:   bash ~/pc-setup/setup-protondrive.sh"
sel storage || echo "  - NTFS data drives:      bash ~/pc-setup/add-ntfs-drives.sh"
sel mail && echo "  - Open Proton Mail Bridge once and sign in, then point your mail client at it"
sel gaming && echo "  - In Steam: Settings > Compatibility > select GE-Proton (installed via ProtonUp-QT);"
sel gaming && echo "    launch games with MANGOHUD=1 for the FPS overlay (configure in Goverlay)"
sel cloud && echo "  - OneDrive: first sync finishes in the background; check journalctl --user -u onedrive"
echo "  - reboot when nothing else is pending"
