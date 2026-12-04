# Disk layout, applied by disko at install time. THIS WIPES THE DISK.
#
# Check the device name on the mini PC with `lsblk` first:
#   - NVMe SSD: /dev/nvme0n1 (most N100 mini PCs)
#   - SATA SSD: /dev/sda — but your Ventoy USB stick may also be /dev/sda!
#   - eMMC:     /dev/mmcblk0
# Pass the right one at install time (see README) or change the default below.
#
# Layout: 1 GiB EFI partition + LVM. The root volume is 100 GiB and the rest of the
# volume group "pool" is left free on purpose. Use it later for an Incus LVM storage
# pool, or grow root online with `lvextend -r -L +50G /dev/pool/root`.
# (ext4 can grow while mounted but can't shrink, so it's easier to start small.)
{ lib, ... }:
{
  disko.devices = {
    disk.main = {
      device = lib.mkDefault "/dev/nvme0n1";
      type = "disk";
      content = {
        type = "gpt";
        partitions = {
          ESP = {
            size = "1G";
            type = "EF00";
            content = {
              type = "filesystem";
              format = "vfat";
              mountpoint = "/boot";
              mountOptions = [ "umask=0077" ];
            };
          };
          lvm = {
            size = "100%";
            content = {
              type = "lvm_pv";
              vg = "pool";
            };
          };
        };
      };
    };
    lvm_vg.pool = {
      type = "lvm_vg";
      lvs.root = {
        size = "100G";
        content = {
          type = "filesystem";
          format = "ext4";
          mountpoint = "/";
          mountOptions = [ "noatime" ];
        };
      };
    };
  };
}
