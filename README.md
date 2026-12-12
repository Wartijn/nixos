# Home lab

NixOS configuration for an Intel N100 mini PC, managed as a Nix flake.
It started as a fork of [nixos-anywhere-examples](https://github.com/nix-community/nixos-anywhere-examples).

```
flake.nix                               inputs (nixpkgs 26.11, disko, comin, sops-nix) and the `homelab` system
hosts/homelab/default.nix               the machine: users, SSH, packages, services
hosts/homelab/secrets.nix               which encrypted secrets the box gets (sops-nix)
hosts/homelab/syncthing.nix             Syncthing: the synced notes folder and the devices it syncs with
hosts/homelab/disk-config.nix           disk layout (used by disko at install time)
hosts/homelab/hardware-configuration.nix kernel modules / CPU settings for the N100
.github/workflows/check.yml             CI: checks formatting and builds the system on every PR
.github/workflows/test-on-homelab.yml   deploys a PR to the box for testing (label)
.sops.yaml                              who can decrypt the secrets
```

Secrets (passwords, API tokens) go in an encrypted file: see [SECRETS.md](SECRETS.md).

## Before installing

1. Put your **public** SSH key in `sshKeys` in `hosts/homelab/default.nix`.
   The build stops with an error until you do, so you can't lock yourself out.
2. Check the username (`martijn`), hostname (`homelab`) and time zone in the same file.

## Install from the NixOS live USB

1. In the mini PC's BIOS, make sure it boots in **UEFI** mode and Secure Boot is off.
2. Boot the Ventoy stick and pick the NixOS minimal ISO.
3. Plug in the Ethernet cable. The network connects automatically.
4. *(Optional but easier)* Continue from your laptop so you can paste commands:
   run `passwd` to give the `nixos` user a password, find the IP with `ip a`,
   then `ssh nixos@<ip>` from your laptop.
5. Find the disk to install to:
   ```sh
   lsblk
   ```
   The config assumes the SSD is **`/dev/sda`** (on the first try, the Ventoy
   stick was `/dev/sdb`). These names can swap between boots, so check that `sda`
   is the SSD's size and not the stick's. If they've swapped, change `device` in
   `hosts/homelab/disk-config.nix` in the next step. The next steps **erase the
   whole disk**.
6. Turn on flakes (for both you and root), then get the config:
   ```sh
   mkdir -p ~/.config/nix
   echo "experimental-features = nix-command flakes" > ~/.config/nix/nix.conf
   sudo mkdir -p /root/.config/nix
   sudo cp ~/.config/nix/nix.conf /root/.config/nix/
   git clone https://github.com/Wartijn/nixos
   cd nixos
   ```
7. *(Only on different hardware)* `hosts/homelab/hardware-configuration.nix` was
   detected on this mini PC (see [Hardware config](#hardware-config)), so skip this
   step when you reinstall it. On another machine, replace it with one detected there:
   ```sh
   nixos-generate-config --no-filesystems --show-hardware-config > hosts/homelab/hardware-configuration.nix
   nix fmt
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
and push them so the repo matches the machine.

## Making changes later

Change the config in a PR. CI checks that the files are formatted (run `nix fmt`
to fix them) and builds it, and after you merge, the box deploys it by itself:
[comin](https://github.com/nlewo/comin) polls `main` every minute and switches to
each new commit. Check on it with:

```sh
comin status
journalctl -u comin -f
```

To try a PR on the box before merging, add the **`test-on-homelab`** label to it.
A workflow pushes the PR to the `testing-homelab` branch, and comin activates it
with `test`: it's live until the next reboot, without a boot menu entry. New
pushes to the PR are deployed too. Remove the label or close the PR, and the box
goes back to `main`. The PR has to be up to date with `main` (use **Update branch**),
and only one PR can be on the box at a time.

Without a PR, push any branch that's based on `main` there yourself:
`git push -f origin HEAD:testing-homelab`.

You can still apply a config by hand, for example before comin is running, on the box:

```sh
sudo nixos-rebuild switch --flake github:Wartijn/nixos#homelab
```

Or apply it from your laptop (needs Nix installed there):

```sh
nixos-rebuild switch --flake .#homelab --target-host martijn@homelab.local --sudo
```

Every rebuild adds a boot menu entry, so if a change breaks something you can boot
the previous generation, or run `sudo nixos-rebuild switch --rollback`.

To update packages, run `nix flake update`, then open a PR with the new `flake.lock`.

## Tailscale

The box runs Tailscale, so you can reach it from anywhere on your tailnet. After the
first rebuild with Tailscale in it, log the box in once:

```sh
sudo tailscale up
```

Open the URL it prints (on your phone or laptop), sign in to your Tailscale account
and approve the device. Then in the admin console (login.tailscale.com), open the
`homelab` machine's menu and choose **Disable key expiry**, so the box doesn't drop
off the tailnet after 180 days.

From then on, `ssh martijn@homelab` works from any device on the tailnet, and so do
any web services on the box. SSH still uses your own keys, not Tailscale SSH.

## Syncthing (notes)

The box runs [Syncthing](https://syncthing.net) and keeps a `notes` folder in sync
with the laptop and the phone. It's always on, so the laptop and phone never have to
be online at the same time: each syncs with the box when it can. The box keeps old
versions of changed or deleted notes for a year, in
`/var/lib/syncthing/notes/.stversions`.

It syncs only over the LAN and Tailscale: global discovery and relays are off on every
device. With discovery on, anyone could look up a device's IP address from its device
ID, and those IDs are public in this repo. The laptop syncs over the LAN, so it only
syncs at home. The phone syncs over the LAN at home and needs **Tailscale on** to sync
away from home.

Everything on the box is set in `hosts/homelab/syncthing.nix`, including which
devices may connect. Devices are paired by **device ID**, so setting it up goes in
this order:

1. **Install Syncthing on the laptop** (Arch) and start it for your user:
   ```sh
   sudo pacman -S syncthing
   systemctl --user enable --now syncthing.service
   ```
   Open its GUI at <http://127.0.0.1:8384>. Under **Actions > Settings > Connections**,
   untick **Global Discovery** and **Enable Relaying**, and save. Then copy the laptop's
   ID from **Actions > Show ID**.
2. **On the iPhone, install [Obsidian](https://apps.apple.com/app/id1557175442)
   and [Synctrain](https://apps.apple.com/app/id6553985316)** (a free Syncthing app).
   In Obsidian, create a vault called `notes` and store it **on this iPhone**, not in
   iCloud. In Synctrain's settings, turn off **global discovery** and **relaying**, then
   copy the phone's device ID. Install Tailscale on the phone too, if it isn't yet.
3. **Put both IDs in `devices` in `hosts/homelab/syncthing.nix`** and merge that in a
   PR. The box then shares `notes` with both devices.
4. **Get the box's ID.** Its GUI only listens on the box itself, so tunnel to it over
   SSH (local port 8385, because the laptop's own Syncthing uses 8384):
   ```sh
   ssh -N -L 8385:127.0.0.1:8384 martijn@homelab.local
   ```
   Open <http://127.0.0.1:8385>, choose **Actions > Show ID**, then stop the tunnel
   with Ctrl+C. (Over Tailscale, use `martijn@homelab` instead.) SSH is only for
   reaching this GUI: syncing itself doesn't use SSH, so it never needs your YubiKey.
5. **Laptop:** in its GUI, **Add Remote Device**, paste the box's ID and name it
   `homelab`. Under **Advanced**, set **Addresses** to
   `tcp://homelab.local:22000, dynamic`: the box's LAN name, plus finding it on the
   LAN automatically if that name doesn't resolve. Within a minute it asks to add the
   `notes` folder: accept, and set the **Folder Path** to `~/notes`. Then edit the
   `.md` files there with any editor.
6. **iPhone:** in Synctrain, add the box as a device with its ID. Add the address
   `tcp://homelab:22000` (the box's Tailscale name, for away from home) and keep
   **Use default addresses** on (finds the box on the LAN). When it offers the
   `notes` folder, accept it and choose to store it in an **existing / external
   folder**: pick *On My iPhone > Obsidian > notes*, the vault from step 2. Have it
   sync all files, not only the ones you select, or Obsidian won't see them. If
   Synctrain can't reach the Obsidian folder, turn off Obsidian's **Require Face ID**
   setting.

**Syncing on the iPhone:** iOS only lets Synctrain run briefly in the background, so
notes sync when Synctrain is open and now and then in the background, not
continuously. Open Synctrain for a few seconds before and after writing in Obsidian.
A Shortcuts automation ("When Obsidian is opened > Open Synctrain") makes that easier.

**Conflicts:** if a note is changed on two devices before they sync, Syncthing keeps
both, and renames one to `<name>.sync-conflict-<date>-<time>-<device>.md`. Merge them
by hand and delete the conflict file.

Some files aren't synced on purpose (editor swap files, Obsidian's per-device
`workspace.json`): see `ignorePatterns` in `hosts/homelab/syncthing.nix`. That includes
every file or folder whose name starts with `tmp` (`tmp.md`, `tmp/`, ...), in any
folder: use those for scratch notes that stay on one device.

## Disk layout

1 GiB EFI partition, then LVM volume group `pool` with a 100 GiB ext4 root.
The rest of the disk is left unallocated in `pool` on purpose: use it for an Incus
storage pool later, or grow root while it's running:

```sh
sudo lvextend -r -L +50G /dev/pool/root
```

## Hardware config

`hosts/homelab/hardware-configuration.nix` was generated on the box by
`nixos-generate-config`, so don't edit it by hand: regenerating it overwrites your
changes. Put your own settings in `hosts/homelab/default.nix` (that's what the
file's header means by `/etc/nixos/configuration.nix`).

To regenerate it, run this in the repo on your laptop, then format the result,
because the generated file doesn't follow the repo's style:

```sh
ssh martijn@homelab.local sudo nixos-generate-config --no-filesystems --show-hardware-config > hosts/homelab/hardware-configuration.nix
nix fmt
```

`--no-filesystems` leaves out the file systems, because `disk-config.nix` already
defines them. Without Nix on your laptop, use the box's `nixfmt` instead of `nix fmt`:

```sh
ssh martijn@homelab.local nix run --inputs-from github:Wartijn/nixos nixpkgs#nixfmt -- - \
  < hosts/homelab/hardware-configuration.nix > /tmp/hw.nix \
  && mv /tmp/hw.nix hosts/homelab/hardware-configuration.nix
```
