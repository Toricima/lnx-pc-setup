#!/usr/bin/env bash
# CachyOS fresh-install setup: core apps, yay, AUR packages, OneDrive, Vibe.
# Run from any shell (fish included) with:  bash ~/pc-setup/setup.sh
set -euo pipefail

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

# --- 0. Make sure multilib is enabled (required for Steam) -------------------
step "Checking multilib repo"
if ! grep -q '^\[multilib\]' /etc/pacman.conf; then
  sudo sed -i '/^#\[multilib\]/,/^$/ s/^#//' /etc/pacman.conf
  echo "multilib enabled in /etc/pacman.conf"
else
  echo "multilib already enabled"
fi

# --- 1. Full system update + official repo packages --------------------------
step "Updating system and installing repo packages"
sudo pacman -Syu --noconfirm
sudo pacman -S --noconfirm --needed \
  base-devel git curl wget unzip jq \
  ntfs-3g fuse3 \
  rclone \
  steam discord blender godot \
  mangohud lib32-mangohud goverlay protontricks gamemode lib32-gamemode \
  qpwgraph pavucontrol easyeffects \
  libreoffice-fresh ttf-liberation noto-fonts 7zip keepassxc \
  pycharm-community-edition \
  snapper btrfs-assistant pacman-contrib btop fastfetch

# --- 2. yay-bin (AUR helper) --------------------------------------------------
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

# --- 3. AUR packages -----------------------------------------------------------
step "Installing AUR packages"
# protonmail-bridge : Proton Mail desktop bridge (IMAP/SMTP for your mail client)
# onedrive-abraunegg: official OneDrive sync client, syncs to ~/one-drive
# alsa-scarlett-gui : mixer GUI for Scarlett 4th gen; a 3rd gen Solo works without it
# zsa-keymapp-bin   : ZSA Keymapp (Moonlander/Voyager/ErgoDox EZ/Planck EZ)
# protonup-qt       : install/manage GE-Proton for Steam
# grub-btrfs-git    : show btrfs snapshots in the GRUB boot menu (rollback)
# clion, rustrover  : JetBrains IDEs (big downloads ~1GB each)
yay -S --noconfirm --needed \
  protonmail-bridge \
  onedrive-abraunegg \
  alsa-scarlett-gui \
  zsa-keymapp-bin \
  protonup-qt \
  grub-btrfs-git \
  clion \
  rustrover

# --- 4. OneDrive -> ~/one-drive ------------------------------------------------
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

# --- 5. Proton Drive -----------------------------------------------------------
step "Proton Drive"
echo "Set up separately after this script:"
echo "  bash ~/pc-setup/setup-protondrive.sh   # mounts Proton Drive at ~/protodrive"

# --- 6. Vibe (Mistral CLI) -----------------------------------------------------
step "Installing Vibe"
if ! command -v vibe >/dev/null 2>&1; then
  curl -LsSf https://mistral.ai/vibe/install.sh | bash
else
  echo "vibe already installed: $(vibe --version)"
fi
echo "If 'vibe' is not found afterwards, restart your shell or add the"
echo "directory shown by the installer to your PATH."

# --- 7. Focusrite Scarlett Solo -------------------------------------------------
step "Focusrite Scarlett Solo"
echo "The Solo is USB class-compliant: audio works out of the box via PipeWire,"
echo "no driver install needed. alsa-scarlett-gui (installed above) provides a"
echo "mixer GUI for 4th-gen models."
echo "After plugging it in, verify with:  pactl list sources | grep -i scarlett"

# --- 8. ZSA keyboard udev rules (needed for Keymapp to flash) -------------------
step "ZSA keyboard udev rules"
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

# --- 9. Btrfs snapshots (roll back a bad update from the GRUB menu) ------------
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

# --- 10. Housekeeping -----------------------------------------------------------
step "Housekeeping"
sudo systemctl enable --now paccache.timer
echo "paccache.timer enabled (package cache keeps only the last 3 versions)."

# --- Done ----------------------------------------------------------------------
step "Done"
echo "Next steps:"
echo "  1. bash ~/pc-setup/add-ntfs-drives.sh    # mount your NTFS data drives"
echo "  2. bash ~/pc-setup/setup-protondrive.sh  # mount Proton Drive at ~/protodrive"
echo "  3. Open Proton Mail Bridge once and sign in, then point your mail client at it"
echo "  4. After reboot: replug the ZSA keyboard and open Keymapp to flash/configure it"
echo "  5. In Steam: Settings > Compatibility > select GE-Proton (installed via ProtonUp-QT);"
echo "     launch games with MANGOHUD=1 for the FPS overlay (configure in Goverlay)"
echo "  6. reboot"
