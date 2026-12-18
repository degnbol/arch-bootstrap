#!/usr/bin/env bash
# Install Arch on DISK from the live USB, as root, then run chroot.sh in it.
# Usage: live.sh DISK HOSTNAME [SWAP]
#   DISK      whole disk to wipe, e.g. /dev/nvme0n1 (see lsblk)
#   HOSTNAME  e.g. air-arch
#   SWAP      swap size, for hibernation (default 16G; can be less than RAM)
# Wipes DISK: one OS on the disk.
# https://wiki.archlinux.org/title/Installation_guide
set -euo pipefail
cd "$(dirname "$0")"
disk=$1 hostname=$2 swap=${3:-16G}
user=degnbol

# Partition N of $disk: /dev/nvme0n1 → /dev/nvme0n1p1, /dev/sda → /dev/sda1.
part() { if [[ $disk == *[0-9] ]]; then echo "${disk}p$1"; else echo "$disk$1"; fi; }

[[ $(cat /sys/firmware/efi/fw_platform_size) == 64 ]] || { echo "Not booted in 64-bit UEFI mode" >&2; exit 1; }
ping -c 1 archlinux.org > /dev/null
timedatectl set-timezone Europe/London

lsblk "$disk"
read -rp "This wipes $disk. Type $disk to continue: " answer
[[ $answer == "$disk" ]] || { echo "Stopped" >&2; exit 1; }

# GPT: EFI, swap, root (rest of disk).
sfdisk --wipe always --wipe-partitions always "$disk" << EOF
label: gpt
size=512M, type=uefi
size=$swap, type=swap
type=linux
EOF
mkfs.fat -F 32 "$(part 1)"
mkswap "$(part 2)"
mkfs.ext4 -F "$(part 3)"

# Root first, otherwise it hides /mnt/boot.
mount --mkdir "$(part 3)" /mnt
mount --mkdir "$(part 1)" /mnt/boot
swapon "$(part 2)"

if grep -q AuthenticAMD /proc/cpuinfo; then ucode=amd-ucode; else ucode=intel-ucode; fi
pacstrap -K /mnt base linux linux-firmware "$ucode" iwd sudo efibootmgr zsh git github-cli openssh vim neovim
genfstab -U /mnt >> /mnt/etc/fstab

# Broadcom BCM4360 (MacBook): if bcma was blacklisted via kernel param,
# install the proprietary wl driver into the new system so wifi works after reboot.
if grep -q 'module_blacklist=bcma' /proc/cmdline; then
    echo "Broadcom detected (bcma blacklisted). Installing broadcom-wl-dkms."
    # DKMS build error for the live ISO kernel is expected — it will build correctly
    # on first boot when the installed kernel matches the headers.
    pacstrap /mnt broadcom-wl-dkms linux-headers
    echo 'blacklist bcma' > /mnt/etc/modprobe.d/broadcom-wl.conf
fi

# DNS after reboot. arch-chroot mounts the live system's resolv.conf over this
# file while it runs, so it is written from outside.
echo 'nameserver 8.8.4.4' > /mnt/etc/resolv.conf

# This repo, for chroot.sh, which moves it to the user's home for login.sh.
cp -a "$PWD" /mnt/root/arch-bootstrap
arch-chroot /mnt bash /root/arch-bootstrap/chroot.sh "$hostname" "$disk" "$user"

umount -R /mnt
echo "Done. Remove the USB, reboot, log in as $user and run ~/arch-bootstrap/login.sh"
