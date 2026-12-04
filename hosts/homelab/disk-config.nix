# Disk layout, applied by disko at install time. THIS WIPES THE DISK.
#
# This mini PC has a SATA SSD, which showed up as /dev/sda (Ventoy stick: /dev/sdb).
# sdX names can swap between boots, so run `lsblk` again right before installing.
#
# Layout: 1 GiB EFI partition + LVM. The root volume is 100 GiB and the rest of the
# volume group "pool" is left free on purpose. Use it later for an Incus LVM storage
# pool, or grow root online with `lvextend -r -L +50G /dev/pool/root`.
# (ext4 can grow while mounted but can't shrink, so it's easier to start small.)
{ lib, ... }:
{
  disko.devices = {
    disk.main = {
      device = lib.mkDefault "/dev/sda";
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
