# Home lab

NixOS configuration for an Intel N100 mini PC, managed as a Nix flake.
It started as a fork of [nixos-anywhere-examples](https://github.com/nix-community/nixos-anywhere-examples).

```
flake.nix                               inputs (nixpkgs 26.11, disko) and the `homelab` system
hosts/homelab/default.nix               the machine: users, SSH, packages, services
hosts/homelab/disk-config.nix           disk layout (used by disko at install time)
hosts/homelab/hardware-configuration.nix kernel modules / CPU settings for the N100
.github/workflows/check.yml             CI: builds the system on every PR
```

## Before installing

1. Put your **public** SSH key in `sshKeys` in `hosts/homelab/default.nix`.
   The build stops with an error until you do, so you can't lock yourself out.
2. Check the username (`martijn`), hostname (`homelab`) and time zone in the same file.

## Install from the NixOS live USB

1. In the mini PC's BIOS, make sure it boots in **UEFI** mode and Secure Boot is off.
2. Boot the Ventoy stick and pick the NixOS minimal ISO.
3. Connect to the network. Ethernet works automatically. For the hotel Wi-Fi:
   ```sh
   sudo nmcli device wifi connect "Hotel 1926 - Guest Wi-Fi" password welcometo1926
   ```
   (The live USB doesn't know about this repo, so this one step stays manual.
   The installed system connects to this network by itself, see `default.nix`.)
   If the hotel uses a sign-in page in the browser, this won't get you online:
   use Ethernet if the room has a port.
4. *(Optional but easier)* Continue from your laptop so you can paste commands:
   run `passwd` to give the `nixos` user a password, find the IP with `ip a`,
   then `ssh nixos@<ip>` from your laptop.
5. Find the disk to install to:
   ```sh
   lsblk
   ```
   The config assumes **`/dev/nvme0n1`**. If your SSD has another name, change
   `device` in `hosts/homelab/disk-config.nix` in the next step. Don't pick the
   Ventoy stick: the next steps **erase the whole disk**.
6. Get the config. The repo is private, so sign in to GitHub first. `gh auth login`
   shows a code: open the link on your phone, enter the code, and answer **Yes**
   when it asks to authenticate Git.
   ```sh
   export NIX_CONFIG="experimental-features = nix-command flakes"
   nix shell nixpkgs#gh
   gh auth login --hostname github.com --git-protocol https --web
   gh repo clone Wartijn/nixos-anywhere
   cd nixos-anywhere
   ```
7. *(Optional)* Replace the generic hardware config with one detected for this exact machine:
   ```sh
   nixos-generate-config --no-filesystems --show-hardware-config > hosts/homelab/hardware-configuration.nix
   ```
8. Partition, format and mount the disk (this wipes it):
   ```sh
   sudo nix run github:nix-community/disko/latest -- --mode destroy,format,mount --flake .#homelab
   ```
9. Install:
   ```sh
   sudo nixos-install --flake .#homelab
   ```
   At the end it asks for a **root password**. Set one: it's your way in at the
   console if SSH ever fails.
10. `reboot`, and remove the USB stick when the screen goes dark.
11. From your laptop:
    ```sh
    ssh martijn@homelab.local
    ```
    (Or use the IP address if `.local` names don't resolve on your network.)

If you changed any files during the install (disk device, hardware config), commit
and push them from the live USB before rebooting (`git commit -am "..." && git push`),
so the repo matches the machine.

12. Put a copy of the repo on the box for future rebuilds:
    ```sh
    gh auth login --hostname github.com --git-protocol https --web
    gh repo clone Wartijn/nixos-anywhere ~/nixos-anywhere
    ```

## Making changes later

Change the config in a PR. CI builds it, and after you merge, apply it on the box:

```sh
cd ~/nixos-anywhere && git pull
sudo nixos-rebuild switch --flake .#homelab
```

Or apply it from your laptop (needs Nix installed there):

```sh
nixos-rebuild switch --flake .#homelab --target-host martijn@homelab.local --sudo
```

Every rebuild adds a boot menu entry, so if a change breaks something you can boot
the previous generation, or run `sudo nixos-rebuild switch --rollback`.

To update packages, run `nix flake update`, then open a PR with the new `flake.lock`.

## Disk layout

1 GiB EFI partition, then LVM volume group `pool` with a 100 GiB ext4 root.
The rest of the disk is left unallocated in `pool` on purpose: use it for an Incus
storage pool later, or grow root while it's running:

```sh
sudo lvextend -r -L +50G /dev/pool/root
```
