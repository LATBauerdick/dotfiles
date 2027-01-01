# NixOS guest under libvirt on umac (machines/uvm2-host.nix). disk-image.nix gives the
# file systems, the boot loader and `system.build.image`, the disk it is started from:
#   nix build .#nixosConfigurations.uvm2.config.system.build.image
{ modulesPath, lib, ... }:
let
  share = tag: {
    device = tag;
    fsType = "virtiofs";
    options = [ "nofail" "nosuid" "nodev" ];
  };
in {
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
    (modulesPath + "/virtualisation/disk-image.nix")
  ];

  boot.kernelParams = [ "console=ttyS0,115200" ];
  boot.loader.systemd-boot.configurationLimit = 5; # the image's boot partition is small
  fileSystems."/boot".options = [ "fmask=0077" "dmask=0077" ];
  services.fstrim.enable = true;

  # Only these folders of umac, never its whole home: this list and the one in
  # uvm2-host.nix are the VM's boundary.
  fileSystems."/home/latb/Notes" = share "notes";
  fileSystems."/home/latb/aiws" = share "aiws";
  fileSystems."/home/latb/Sync/clutter" = share "clutter";
  fileSystems."/home/latb/Sync/AlbumsPlayed" = share "albums";

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
}
