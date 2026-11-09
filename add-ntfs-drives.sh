#!/usr/bin/env bash
# Add NTFS data drives to /etc/fstab (UUID-based, nofail) and mount them.
# Safe to re-run: partitions already in /etc/fstab are skipped.
# Run with:  bash ~/pc-setup/add-ntfs-drives.sh
set -euo pipefail

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }

step "Making sure ntfs-3g is installed"
sudo pacman -S --noconfirm --needed ntfs-3g jq

step "Finding NTFS partitions"
mapfile -t candidates < <(lsblk --json --output NAME,FSTYPE,UUID,LABEL,MOUNTPOINTS \
  | jq -r '[.. | objects | select(.fstype? == "ntfs")]
           | .[] | [.name, .uuid, (.label // ""), ((.mountpoints // []) | join(","))] | @tsv')

step "Checking for BitLocker-encrypted partitions"
# lsblk reports active BitLocker volumes with fstype "BitLocker"...
mapfile -t bitlocker < <(lsblk --json --output NAME,FSTYPE,UUID,LABEL \
  | jq -r '[.. | objects | select(.fstype? == "BitLocker")] | .[] | [.name, .uuid, (.label // "")] | @tsv')
# ...but some still probe as plain ntfs, so also scan the first MiB of every NTFS
# partition for the BitLocker metadata signature "-FVEK" (read-only, no writes).
while IFS=$'\t' read -r name uuid label mount; do
  if sudo dd if="/dev/$name" bs=1M count=1 2>/dev/null | grep -aqm1 -- '-FVEK'; then
    bitlocker+=("$name	$uuid	$label")
  fi
done < <(printf '%s\n' "${candidates[@]}")

if [ ${#bitlocker[@]} -gt 0 ]; then
  echo "WARNING: BitLocker-encrypted partition(s) detected - do NOT format or write to these:"
  for entry in "${bitlocker[@]}"; do
    IFS=$'\t' read -r name uuid label <<<"$entry"
    echo "  /dev/$name (label=${label:-<none>}, uuid=$uuid)"
  done
  echo "They are excluded from the fstab setup. To read them you need dislocker plus"
  echo "the recovery key or password:  sudo pacman -S dislocker"
else
  echo "No BitLocker encryption detected."
fi

if [ ${#candidates[@]} -eq 0 ]; then
  echo "No NTFS partitions found."
  exit 0
fi

# Keep only partitions not already referenced in /etc/fstab
mapfile -t todo < <(printf '%s\n' "${candidates[@]}" | while IFS=$'\t' read -r name uuid label mount; do
  if ! grep -q "UUID=$uuid" /etc/fstab; then
    printf '%s\t%s\t%s\t%s\n' "$name" "$uuid" "$label" "$mount"
  fi
done)

if [ ${#todo[@]} -eq 0 ]; then
  echo "All NTFS partitions are already in /etc/fstab."
  exit 0
fi

echo "NTFS partitions not yet in /etc/fstab:"
i=1
for entry in "${todo[@]}"; do
  IFS=$'\t' read -r name uuid label mount <<<"$entry"
  printf '  %d) /dev/%-14s label=%-20s uuid=%s%s\n' \
    "$i" "$name" "${label:-<none>}" "$uuid" "${mount:+  (currently at $mount)}"
  i=$((i + 1))
done
echo
read -r -p "Which to add? (numbers separated by spaces, 'all', or empty to skip): " choice

case "$choice" in
  "")
    echo "Nothing to do."
    exit 0
    ;;
  all)
    selection=("${todo[@]}")
    ;;
  *)
    selection=()
    for n in $choice; do
      if [[ "$n" =~ ^[0-9]+$ ]] && [ "$n" -ge 1 ] && [ "$n" -le "${#todo[@]}" ]; then
        selection+=("${todo[$((n - 1))]}")
      fi
    done
    if [ ${#selection[@]} -eq 0 ]; then
      echo "No valid selection."
      exit 1
    fi
    ;;
esac

step "Backing up /etc/fstab"
sudo cp -a /etc/fstab "/etc/fstab.bak.$(date +%Y%m%d-%H%M%S)"
echo "backup written to /etc/fstab.bak.<timestamp>"

step "Adding fstab entries"
uid="$(id -u)"
gid="$(id -g)"
for entry in "${selection[@]}"; do
  IFS=$'\t' read -r name uuid label mount <<<"$entry"
  slug="$(printf '%s' "${label:-$uuid}" | tr '[:upper:] ' '[:lower:]-' | tr -cd '[:alnum:]-')"
  [ -z "$slug" ] && slug="$uuid"
  mnt="/mnt/$slug"
  sudo mkdir -p "$mnt"
  # nofail + short device timeout: an unplugged drive never blocks boot.
  # uid/gid/umask: files are owned by you. windows_names: no Windows-invalid names.
  line="UUID=$uuid $mnt ntfs-3g defaults,nofail,x-systemd.device-timeout=5s,uid=$uid,gid=$gid,umask=022,windows_names,noatime 0 0"
  echo "$line" | sudo tee -a /etc/fstab >/dev/null
  echo "added: $line"
done

step "Mounting"
sudo mount -a

echo
echo "Done. Drives are mounted under /mnt/ and will automount at boot."
echo "If a drive mounts read-only, Windows Fast Startup probably left it"
echo "hibernated. Fix by booting Windows once, disabling Fast Startup"
echo "(Control Panel > Power Options) and shutting down properly - or add"
echo "'remove_hiberfile' to that drive's options in /etc/fstab (deletes hiberfil.sys)."
