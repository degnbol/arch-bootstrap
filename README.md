# arch-bootstrap

Install Arch Linux on a whole disk, up to the first login, for the private
[dotfiles](https://github.com/degnbol/dotfiles) to take over.

## On the live USB

For a MacBook with Broadcom wifi: in the first boot menu press `e` and add
` module_blacklist=bcma` to the kernel command line, otherwise `iwctl device
list` shows no wifi device.

```sh
iwctl --passphrase PASSWORD station wlan0 connect SSID
git clone https://github.com/degnbol/arch-bootstrap
arch-bootstrap/live.sh /dev/nvme0n1 HOSTNAME
```

`iwctl device list` names the device (`wlp3s0` with the Broadcom driver).
`lsblk` lists the disks. `live.sh` asks to type the disk name before it wipes
it, then asks for the root and user passwords.

## After the reboot

```sh
~/arch-bootstrap/login.sh
```

## Files

| File | Runs |
|---|---|
| `live.sh DISK HOSTNAME [SWAP]` | on the live USB: partition, format, `pacstrap`, then `chroot.sh` |
| `chroot.sh HOSTNAME DISK USER` | in the new system: clock, locale, network, user, autologin, EFISTUB boot entry |
| `login.sh` | at the first login: ssh key, GitHub login, clone of the dotfiles, their setup |
