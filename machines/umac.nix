# umac: the iMac 27" of late 2014 (iMac15,1, 16 GB, 2 TB SSD), at home, screen off,
# 24 W. Until 2026-09-19 the disk server (that config: git history before 2026-12-31).
# Now the host of the VM in which Claude and clutter live, and prepared to take over
# umini's disks and services: that role is machines/usrv.nix, this same machine with the
# pools attached. Plans:
#   ~/Notes/Claude/2026-12-31-umac-install.md
#   ~/Notes/Claude/2026-12-31-umini-to-usrv-plan.md
#
# Keep it small: Claude works in the VM, so what runs here is out of its reach. The
# disks' services belong to the host, not to the VM. sudo asks for the password here,
# unlike on umini, and should go on doing so.
{ config, pkgs, lib, ... }:
let
  hostname = "umac";
in {
  imports = [ ./uvm2-host.nix ./home-server.nix ];

  # prepared for the server role, without pools: see usrv.nix
  homeServer.lanInterface = "br0";
  networking.hostId = "31df3e81"; # ZFS wants one; umac's until 2026-09

  system.stateVersion = "26.11";

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.settings.trusted-users = [ "root" "latb" ];
  nix.gc = { automatic = true; dates = "weekly"; options = "--delete-older-than 30d"; };
  nixpkgs.config.allowUnfree = true;

  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 10;
  boot.loader.efi.canTouchEfiVariables = true;
  zramSwap.enable = true;
  swapDevices = [ { device = "/.swapfile"; size = 8192; } ]; # MB; overflow behind zram
  services.fstrim.enable = true;

  # Ethernet only: the Wi-Fi chip needs Broadcom's unmaintained driver
  networking.hostName = lib.mkDefault hostname;
  networking.useDHCP = false; # br0 has the address, see uvm2-host.nix
  networking.firewall.enable = true;

  # Join once by hand: sudo tailscale up. No exit node and no routes here, umini has them.
  # Tailscale SSH is the only way in besides the keyboard, as on the other servers.
  services.tailscale.enable = true;
  services.tailscale.extraSetFlags = [ "--ssh" ];
  services.openssh.enable = lib.mkDefault false; # the server role opens it on the LAN, for Arq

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
