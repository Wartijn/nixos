# Hardware config for an Intel N100 mini PC.
#
# This is a hand-written default that should boot on typical N100 boxes. To use the
# exact config for your machine, run this from the live ISO and commit the result:
#   nixos-generate-config --no-filesystems --show-hardware-config > hosts/homelab/hardware-configuration.nix
# (--no-filesystems because disko-config.nix already defines the file systems.)
{
  config,
  lib,
  modulesPath,
  ...
}:
{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules = [
    "xhci_pci"
    "ahci"
    "nvme"
    "usbhid"
    "usb_storage"
    "sd_mod"
    "sdhci_pci"
  ];
  boot.kernelModules = [ "kvm-intel" ];

  networking.useDHCP = lib.mkDefault true;
  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.cpu.intel.updateMicrocode = lib.mkDefault config.hardware.enableRedistributableFirmware;
}
