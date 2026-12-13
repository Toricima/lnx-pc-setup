# pc-setup — CachyOS fresh-install kit

## Getting this folder onto a fresh install

Primary: this folder is a git repo — push it to a **private** remote (e.g. GitHub), then on the new machine:

```fish
sudo pacman -S --noconfirm git          # only if git is missing
git clone https://github.com/<you>/pc-setup.git ~/pc-setup
bash ~/pc-setup/setup.sh
```

To push it now (one-time):

```fish
cd ~/pc-setup
gh repo create pc-setup --private --source=. --push   # with the gh CLI
# or: create an empty private repo on github.com, then:
git remote add origin https://github.com/<you>/pc-setup.git
git push -u origin main
```

Offline fallback: copy the folder to a USB stick formatted exFAT (`exfatprogs` on the old machine, or format it in Windows), plug it into the new machine and run `bash /run/media/$USER/<usb-label>/pc-setup/setup.sh`.

Keep the repo private or scrub it before making it public — it documents your whole setup. Nothing secret is stored here (OneDrive/rclone tokens live in `~/.config`, not in this repo).

## Running the setup

For a freshly installed CachyOS desktop. Run everything with `bash` (works from fish):

```fish
bash ~/pc-setup/setup.sh             # TUI: pick package groups, then install
bash ~/pc-setup/add-ntfs-drives.sh   # mount NTFS data drives under /mnt/
bash ~/pc-setup/setup-protondrive.sh # mount Proton Drive at ~/protodrive
reboot
```

`setup.sh` opens a checklist (gum) with every package group deselected — pick the ones you want, or choose the `all` row at the top to select everything (`a` also toggles all rows), and confirm. The sudo password is asked once up front and kept alive through the long AUR builds, so nothing re-prompts mid-run. Because sudo needs a terminal, run it interactively or use:

```fish
bash ~/pc-setup/setup.sh --all           # no TUI: install everything
bash ~/pc-setup/setup.sh --dry-run       # preview the full plan, install nothing
bash ~/pc-setup/setup.sh --all --dry-run # same preview (the flags combine)
```

Groups: core CLI tools, NTFS/rclone plumbing, Steam + gaming stack, Discord, Blender/Godot, PipeWire audio (incl. Scarlett GUI), LibreOffice, KeePassXC, btrfs snapshots, OneDrive, Proton Mail Bridge, ZSA Keymapp + udev, each JetBrains IDE separately (heavy AUR builds), and the Vibe CLI. Selective bits (OneDrive sign-in, udev rules, snapper setup) run only when their group is chosen.

## What gets installed

| App | Source | Notes |
|---|---|---|
| Steam | multilib repo (`steam`) | script enables multilib if missing |
| Discord | extra repo (`discord`) | |
| Blender | extra repo (`blender`) | |
| Godot | extra repo (`godot`, v4) | |
| yay-bin | AUR, built with makepkg | AUR helper for everything below |
| protonmail-bridge | AUR | sign in once from the app menu; gives local IMAP/SMTP for your mail client |
| onedrive-abraunegg | AUR | syncs OneDrive to `~/one-drive`, runs as a user service |
| alsa-scarlett-gui | AUR | mixer GUI for Scarlett 4th gen |
| zsa-keymapp-bin | AUR | ZSA Keymapp for Moonlander/Voyager/ErgoDox EZ/Planck EZ; udev rules installed by `setup.sh` |
| protonup-qt | AUR | install/manage GE-Proton builds for Steam |
| clion, rustrover, pycharm | AUR | JetBrains IDEs; large downloads (~1GB each), so the AUR step takes a while. `pycharm` is the full (formerly Professional) edition — Community was discontinued by JetBrains |
| mangohud, lib32-mangohud, goverlay | repos | FPS/overlay (`MANGOHUD=1`), configured via Goverlay |
| protontricks, gamemode, lib32-gamemode | repos | per-game Windows fixes; CPU boost while gaming |
| qpwgraph, pavucontrol, easyeffects | repos | PipeWire routing for the Scarlett, volume control, mic EQ/noise gate |
| libreoffice-fresh, ttf-liberation, noto-fonts, 7zip | repos | open old Office docs, Windows-metric-compatible fonts, RAR/7z archives |
| keepassxc | repo | password manager (database also opens on Windows) |
| snapper, btrfs-assistant, grub-btrfs-git (AUR) | repos/AUR | hourly btrfs snapshots of `/`, rollback from the GRUB menu |
| pacman-contrib, btop, fastfetch | repos | `paccache.timer` cache cleanup, monitoring, system info |
| rclone + fuse3, ntfs-3g | extra repo | Proton Drive mount + NTFS drives |
| Vibe | `curl -LsSf https://mistral.ai/vibe/install.sh \| bash` | restart shell if `vibe` not on PATH |

## Things to know

- **Scarlett Solo**: USB class-compliant, works out of the box with PipeWire — no driver install needed. `alsa-scarlett-gui` is only for mixer control on 4th-gen models. Verify with `pactl list sources | grep -i scarlett`.
- **ZSA keyboard**: `setup.sh` installs `zsa-keymapp-bin` plus a `50-zsa.rules` udev rule (vendor `3297`/`16c0`, group `plugdev`) so Keymapp can flash without sudo. After the reboot, log in again so the `plugdev` group applies, replug the keyboard, and open Keymapp.
- **NTFS drives**: `add-ntfs-drives.sh` adds UUID-based fstab entries with `nofail`, so unplugged drives never block boot. Your data is not touched. It also scans for BitLocker-encrypted partitions (lsblk fstype `BitLocker`, plus the `-FVEK` metadata signature in the first MiB of each NTFS volume — read-only) and warns instead of mounting them; those need `dislocker` and the recovery key/password. If a drive mounts read-only, Windows Fast Startup left it hibernated — disable Fast Startup in Windows and shut down properly (or add `remove_hiberfile` to that fstab line, which deletes `hiberfil.sys`).
- **Steam games on an NTFS drive**: mostly works, but case-sensitivity quirks can cause issues with some games. If a game misbehaves, install it on an ext4/btrfs partition instead.
- **OneDrive**: first run of `setup.sh` asks you to authorize in a browser; the initial sync can take a long time. Check status with `systemctl --user status onedrive`.
- **Proton Drive**: no native Linux app. `setup-protondrive.sh` mounts it at `~/protodrive` via rclone — the backend is unofficial and Proton can break it. Proton also ships an official CLI: https://proton.me/download/drive/cli
- **Snapshots**: if `/` is btrfs (CachyOS default), `setup.sh` creates a snapper config for root and enables hourly snapshots; they show up in the GRUB boot menu via grub-btrfs, so a broken update can be rolled back. Requires GRUB (not systemd-boot).
- **Steam**: after install, open ProtonUp-QT to fetch the latest GE-Proton, then in Steam go to Settings > Compatibility and pick it. Use `MANGOHUD=1 %command%` as a game launch option for the overlay.
- **BitLocker**: not installed by default (you said none of your drives use it). If `add-ntfs-drives.sh` ever flags an encrypted partition, install `dislocker` and unlock it with the recovery key.
- **Re-running**: all scripts are idempotent — already-installed packages and fstab entries are skipped.
