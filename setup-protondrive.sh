#!/usr/bin/env bash
# Mount Proton Drive at ~/protodrive using rclone's (unofficial) protondrive backend.
# Run with:  bash ~/pc-setup/setup-protondrive.sh
set -euo pipefail

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

step "Installing rclone if needed"
sudo pacman -S --noconfirm --needed rclone fuse3

step "Configuring the rclone remote"
echo "In 'rclone config': answer 'n' for a new remote, name it exactly: protondrive"
echo "Then pick 'Proton Drive' from the storage-type list and complete the browser login."
rclone config

step "Creating mount point and systemd user service"
mkdir -p ~/protodrive
mkdir -p ~/.config/systemd/user
cat > ~/.config/systemd/user/rclone-protondrive.service <<'EOF'
[Unit]
Description=Mount Proton Drive at ~/protodrive (rclone)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=/usr/bin/rclone mount protondrive: %h/protodrive --vfs-cache-mode=full --dir-cache-time=30s --poll-interval=15s
ExecStop=/usr/bin/fusermount3 -u %h/protodrive
Restart=on-failure
RestartSec=10

[Install]
WantedBy=default.target
EOF

systemctl --user daemon-reload
systemctl --user enable --now rclone-protondrive.service

echo
echo "Proton Drive is mounted at ~/protodrive. Check with:  ls ~/protodrive"
echo "Caveat: the rclone Proton Drive backend is unofficial and Proton can break it."
echo "Official alternative: Proton Drive CLI - https://proton.me/download/drive/cli"
