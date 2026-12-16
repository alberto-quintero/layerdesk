# Installer ISO

An optional download for people who do not have Linux yet. It is on the
[releases page](https://github.com/alberto-quintero/layerdesk/releases), next to the install script.

**It is an installer, not a finished desktop.** You boot it and install Void Linux on a disk of your computer
or of a VM. Then the desktop is downloaded and installed by the machine itself, the first time it boots:

1. You boot the ISO and run `layerdesk-install` (below).
2. At the first boot of the installed system, the first console shows a progress screen while the desktop and
   its packages are downloaded from Void's own repository and installed. It needs the network and takes about
   5 to 10 minutes.
3. The machine reboots once, and you get the login screen of the desktop, with the user and password you chose.

| File | What it is | Size |
|---|---|---|
| `layerdesk-<version>-installer-x86_64.iso` | A Void Linux live image with `layerdesk-install`. | ~1.3 GB |
| `SHA256SUMS-images` and `SHA256SUMS-images.asc` | The checksum of the ISO, and my GPG signature of that list. | small |

The desktop is not inside the ISO: you always get current packages, and the download stays small.
UEFI boot only, x86_64. It works on a real computer and in a VM (for Proxmox, KVM or QEMU: a UEFI VM, BIOS
`OVMF`, with a blank disk and the ISO attached).

**Do not want an installer?** You do not need the ISO. On a Linux you already have, use the install script from
the [README](../README.md): it does the same job on your own system.

## Verify what you downloaded

The ISO is built on my own machine, not by GitHub Actions, so it has no build attestation (the tarball and
`install.sh` do, see the README). Instead the checksum list is signed with my GPG key:

```sh
curl -fsSL https://github.com/alberto-quintero.gpg | gpg --import
gpg --verify SHA256SUMS-images.asc SHA256SUMS-images
sha256sum -c SHA256SUMS-images --ignore-missing
```

The key fingerprint must be `CD10 4339 88D8 8AE5 A214  42AB 20E8 717A 9AC8 2E7F`.

## Using it

1. Write it to a USB stick (`dd if=layerdesk-<version>-installer-x86_64.iso of=/dev/sdX bs=4M status=progress`)
   or attach it to a VM, and boot it in UEFI mode.
2. Log in as `root`, password `voidlinux` (this is Void's live image), and make sure the network works.
3. Run `layerdesk-install`. It asks for the disk, hostname, user, password, timezone, keymap and locale, and
   **erases the whole disk**: you must type the disk name to continue. For scripted installs see
   `layerdesk-install --help`.
4. Remove the ISO and reboot. The first boot installs the desktop (see below), reboots once more, and you log in
   with the user and password you chose.

The installed system has your user in the `wheel` group (it can use `sudo`), no root password, network through
DHCP, and sshd off unless you gave the installer an SSH key.

Void's own installer (`void-installer`) is on the image too, if you prefer it. Then use the README one-liner.

If you want a bare system instead, run `layerdesk-install --no-firstboot-setup`. Then log in on the console
and run `sh ~/.local/share/layerdesk/setup.sh` when you want the desktop.

## The first boot, in detail

- The first console (tty1) shows a progress screen: three steps (network, desktop install, reboot), the current
  stage, the elapsed time and the latest output. The full output is in `/var/log/layerdesk-firstboot.log`.
- It runs the same `setup.sh` as the README describes, as your user. For that it writes a temporary sudo rule
  that lets this one user run commands without a password; the rule is deleted when the setup ends, whatever the
  result.
- When it finishes it reboots into the login screen.
- If anything fails (no network after about 5 minutes, or `setup.sh` fails), it stops, shows why, and gives you
  a normal login prompt on that console. Nothing is retried: log in and run
  `sh ~/.local/share/layerdesk/setup.sh` yourself, after fixing what the log says.

## What is inside, and licenses

The ISO is Void Linux (https://voidlinux.org) from its `main` repository (no `nonfree`), plus layerdesk. The
installed system and the desktop packages are downloaded from the same repository when you install and at the
first boot. Void's packages keep their own licenses; their sources are at
https://github.com/void-linux/void-packages and the package list is on the installed system (`xbps-query -l`).
layerdesk is MIT licensed.

This project is independent and not affiliated with Void Linux. The ISO comes with **no warranty** of any kind.
If you need something you can audit line by line, use the install script on a system you installed yourself
instead.

## How it is built

`images/layerdesk-install` and `images/layerdesk-firstboot` in this repository are the installer on the ISO and
the script that runs at the first boot. The ISO is built with Void's
[void-mklive](https://github.com/void-linux/void-mklive) on a Void host. The build scripts live in my private
lab repository because they contain my network layout, not because they hide anything.
