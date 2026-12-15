# Images: installer ISO and VM image

Two optional downloads for people who do not have Void Linux yet. Both are on the
[releases page](https://github.com/alberto-quintero/layerdesk/releases), next to the install script.

| File | What it is | Size |
|---|---|---|
| `layerdesk-<version>-installer-x86_64.iso` | Void Linux live image with `layerdesk-install` added. Installs Void on a disk and unpacks layerdesk. | ~1.3 GB |
| `layerdesk-<version>-void-x86_64.qcow2` | A Void Linux system already installed on a 24 GB virtual disk, with layerdesk unpacked. For QEMU, KVM, Proxmox, libvirt. | ~1.8 GB |
| `SHA256SUMS-images` and `SHA256SUMS-images.asc` | Checksums of the two files, and my GPG signature of that list. | small |

Both are **thin**: neither contains the desktop. The XFCE and i3 packages are downloaded from Void's own
repository when you run `setup.sh`, so you always get current packages. UEFI boot only, x86_64.

## Verify what you downloaded

The images are built on my own machine, not by GitHub Actions, so they have no build attestation (the tarball
and `install.sh` do, see the README). Instead the checksum list is signed with my GPG key:

```sh
curl -fsSL https://github.com/alberto-quintero.gpg | gpg --import
gpg --verify SHA256SUMS-images.asc SHA256SUMS-images
sha256sum -c SHA256SUMS-images --ignore-missing
```

The key fingerprint must be `CD10 4339 88D8 8AE5 A214  42AB 20E8 717A 9AC8 2E7F`.

## The installer ISO

1. Write it to a USB stick (`dd if=layerdesk-<version>-installer-x86_64.iso of=/dev/sdX bs=4M status=progress`)
   or attach it to a VM, and boot it in UEFI mode.
2. Log in as `root`, password `voidlinux` (this is Void's live image), and make sure the network works.
3. Run `layerdesk-install`. It asks for the disk, hostname, user, password, timezone, keymap and locale, and
   **erases the whole disk**: you must type the disk name to continue. For scripted installs see
   `layerdesk-install --help`.
4. Reboot, log in on the console, and install the desktop:

   ```sh
   sh ~/.local/share/layerdesk/setup.sh
   ```

   then reboot once more and pick `Xfce Session` on the login screen.

Void's own installer (`void-installer`) is on the image too, if you prefer it. Then use the README one-liner.

## The VM image

Boot it with UEFI (OVMF). On Proxmox: create a VM with BIOS `OVMF (UEFI)`, then
`qm importdisk <vmid> layerdesk-<version>-void-x86_64.qcow2 local` and attach the disk.

- The one user is `layerdesk` with the password `layerdesk`. **The password is expired**: the first console
  login makes you choose a new one. Do that before putting the machine on a network.
- sshd is off. Nothing listens until you enable it.
- The disk is 24 GB. To grow it: `qemu-img resize` the file, then grow the partition and the filesystem inside
  (`growpart` and `resize2fs`).
- Run `sh ~/.local/share/layerdesk/setup.sh` to install the desktop, as above.

## What is inside, and licenses

The images are Void Linux (https://voidlinux.org) from its `main` repository (no `nonfree`), plus layerdesk. Void's
packages keep their own licenses; their sources are at https://github.com/void-linux/void-packages and
the package list is in the image (`xbps-query -l`). layerdesk is MIT licensed.

This project is independent and not affiliated with Void Linux. The images come with **no warranty** of any
kind. If you need something you can audit line by line, use the install script on a system you installed
yourself instead.

## How they are built

`images/layerdesk-install` in this repository is the installer on the ISO. The ISO is built with Void's
[void-mklive](https://github.com/void-linux/void-mklive) on a Void host. The VM image is made by running
`layerdesk-install` on that ISO inside a virtual machine and converting the disk to a compressed qcow2, so it is
exactly what the installer produces. The build scripts live in my private lab repository because they contain
my network layout, not because they hide anything.
