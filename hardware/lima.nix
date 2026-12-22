# NixOS guest under Lima on an Apple Silicon Mac (machines/lima.yaml). Boot and
# disk layout follow the nixos-lima image (its lima.nix, v0.2.2); the lima
# module itself (lima-init, guest agent) is added in flake.nix.
{ modulesPath, pkgs, lib, ... }:
{
  imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];

  # lima-init: creates the user and authorized_keys on first boot, and writes
  # the mounts of lima.yaml into /etc/fstab at every boot.
  services.lima.enable = true;
  # lima-init adds the user imperatively; a rebuild must not remove it.
  users.mutableUsers = true;

  boot.kernelParams = [ "console=tty0" ];
  boot.kernelPackages = pkgs.linuxPackages_latest;
  boot.loader.grub = {
    device = "nodev";
    efiSupport = true;
    efiInstallAsRemovable = true;
  };
  fileSystems."/boot" = {
    device = lib.mkForce "/dev/vda1"; # /dev/disk/by-label/ESP
    fsType = "vfat";
  };
  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    autoResize = true;
    fsType = "ext4";
    options = [ "noatime" "nodiratime" "discard" ];
  };

  nixpkgs.hostPlatform = lib.mkDefault "aarch64-linux";
}
