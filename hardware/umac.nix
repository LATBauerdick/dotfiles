# iMac15,1. Written by hand 2026-12-31: file systems by label, so a new installation
# needs no change here. Labels are given in ~/Notes/Claude/2026-12-31-umac-install.md.
{ config, lib, modulesPath, ... }:
{
  imports = [ (modulesPath + "/installer/scan/not-detected.nix") ];

  boot.initrd.availableKernelModules = [ "xhci_pci" "ahci" "usbhid" "usb_storage" "sd_mod" "sdhci_pci" ];
  boot.kernelModules = [ "kvm-intel" ];

  fileSystems."/" = { device = "/dev/disk/by-label/umacroot"; fsType = "ext4"; };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/UMACBOOT";
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ];
  };

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = true;
}
