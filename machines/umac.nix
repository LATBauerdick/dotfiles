# umac: the iMac 27" of late 2014 (iMac15,1, 16 GB, 2 TB SSD), at home, screen off,
# 24 W. Until 2026-09-19 the disk server (that config: git history before 2026-12-31).
# Now a small host with one job to come: run the VM in which Claude and clutter live,
# in place of the one on Fermilab's ftop. Plan and install steps:
#   ~/Notes/Claude/2026-12-31-umac-install.md
#
# Keep it small: Claude works in the VM, so what runs here is out of its reach. If the
# disks of umini ever move here, their services belong to the host, not to the VM.
{ config, pkgs, lib, ... }:
let
  hostname = "umac";
in {
  imports = [ ./uvm2-host.nix ];
  system.stateVersion = "26.11";

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.settings.trusted-users = [ "root" "latb" ];
  nix.gc = { automatic = true; dates = "weekly"; options = "--delete-older-than 30d"; };
  nixpkgs.config.allowUnfree = true;

  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.efi.canTouchEfiVariables = true;
  zramSwap.enable = true;
  services.fstrim.enable = true;

  # Ethernet only: the Wi-Fi chip needs Broadcom's unmaintained driver
  networking.hostName = hostname;
  networking.useDHCP = false; # br0 has the address, see uvm2-host.nix
  networking.firewall.enable = true;

  # Join once by hand: sudo tailscale up. No exit node and no routes here, umini has them.
  # Tailscale SSH is the only way in besides the keyboard, as on the other servers.
  services.tailscale.enable = true;
  services.tailscale.extraSetFlags = [ "--ssh" ];
  services.openssh.enable = false;

  # A new identity, made at the first start. The old one went to umini in October and
  # must never run here again.
  services.syncthing = {
    enable = true;
    user = "latb";
    dataDir = "/home/latb";
    openDefaultPorts = true;
  };
  boot.kernel.sysctl."fs.inotify.max_user_watches" = 204800;

  # the VM itself: uvm2-host.nix
  users.users.latb.extraGroups = [ "libvirtd" ];

  users.users.latb.linger = true; # Rex server (flake.nix) runs without a login

  systemd.targets.sleep.enable = false;
  systemd.targets.suspend.enable = false;
  systemd.targets.hibernate.enable = false;
  systemd.targets.hybrid-sleep.enable = false;

  # screen off after 10 minutes; "file:", since "tty" waits for agetty forever
  boot.kernelParams = [ "consoleblank=600" ];
  systemd.services.console-blank = {
    description = "Console blanking and DPMS powerdown on tty1";
    wantedBy = [ "multi-user.target" ];
    after = [ "getty@tty1.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      StandardInput = "file:/dev/tty1";
      StandardOutput = "file:/dev/tty1";
      ExecStart = "${pkgs.util-linux}/bin/setterm --blank 10 --powersave powerdown --powerdown 15 --term linux";
    };
  };

  programs.zsh.enable = true;
  environment.systemPackages = with pkgs; [ git gnumake gcc curl vim lm_sensors smartmontools usbutils ];
  services.smartd.enable = true;

  time.timeZone = "America/Chicago";
  i18n.defaultLocale = "en_US.UTF-8";
}
