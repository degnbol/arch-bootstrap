#!/usr/bin/env bash
# Configure the new system, as root inside arch-chroot. live.sh runs it.
# Usage: chroot.sh HOSTNAME DISK USER
# Asks for the root and user passwords.
set -euo pipefail
cd "$(dirname "$0")"
hostname=$1 disk=$2 user=$3

# Partition N of $disk, as in live.sh.
part() { if [[ $disk == *[0-9] ]]; then echo "${disk}p$1"; else echo "$disk$1"; fi; }

# Needed for a weird sudo issue to be fixed
ln -sf /usr/share/zoneinfo/Europe/London /etc/localtime
hwclock --systohc

# Locales: en_US for LANG, da_DK for LC_MONETARY.
# https://wiki.archlinux.org/title/Installation_guide#Localization
sed -i 's/^#\(\(en_US\|da_DK\)\.UTF-8 UTF-8\)/\1/' /etc/locale.gen
locale-gen
echo 'LANG=en_US.UTF-8' > /etc/locale.conf
echo 'KEYMAP=us' > /etc/vconsole.conf
echo "$hostname" > /etc/hostname

# WiFi after reboot, with automatic IP config.
systemctl enable iwd
mkdir -p /etc/iwd
printf '[General]\nEnableNetworkConfiguration=true\n' > /etc/iwd/main.conf

# The user, with sudo through the wheel group.
id "$user" &> /dev/null || useradd -m -G wheel "$user"
echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/wheel
chmod 440 /etc/sudoers.d/wheel
visudo -c -f /etc/sudoers.d/wheel
echo "Password for root:"
passwd
echo "Password for $user:"
passwd "$user"

# Log in automatically on tty1, where the login profile can start a compositor.
# https://wiki.archlinux.org/title/Getty#Virtual_console
mkdir -p /etc/systemd/system/getty@tty1.service.d
sed "s/degnbol/$user/" autologin.conf > /etc/systemd/system/getty@tty1.service.d/autologin.conf

# EFISTUB: a UEFI boot entry for the kernel, no boot manager. resume= is the
# swap partition, for hibernation (the systemd hook in mkinitcpio.conf reads it).
# The microcode hook puts the microcode in the initramfs.
if ! efibootmgr | grep -q $'^Boot[0-9A-F]*\\* Arch\t'; then
    root_uuid=$(blkid -s UUID -o value "$(part 3)")
    swap_uuid=$(blkid -s UUID -o value "$(part 2)")
    efibootmgr --disk "$disk" --part 1 --create --label Arch --loader /vmlinuz-linux \
        --unicode "root=UUID=$root_uuid resume=UUID=$swap_uuid rw initrd=\\initramfs-linux.img"
fi

# This repo, copied in by live.sh, for login.sh.
if [[ -d /root/arch-bootstrap ]]; then
    mv /root/arch-bootstrap "/home/$user/arch-bootstrap"
    chown -R "$user:$user" "/home/$user/arch-bootstrap"
fi
