# umini — Mac mini Late 2012 (Macmini6,2, i7-3615QM, 16 GB), NixOS.
# The home ZFS/media server before umac (until ~2023); takes the role back from
# upro (decided 2026-10-03: upro and lstu are FNAL property, umini is private).
# Rebuilt 2026-10-04 from upro.nix's server half on umac.nix's x86 base.
#
# The disks and services are in home-server.nix since 2026-12-31, shared with umac, which
# takes them over: ~/Notes/Claude/2026-12-31-umini-to-usrv-plan.md. On that day `pools`
# below becomes [ ] and syncthing goes off: its identity (OMJXHGY) must never run twice.
#
# History: plex/jellyfin datasets were renamed -umac -> -umini on 2026-11-14 (z3/d/plex-umini,
# z3/d/jellyfin-umini); /data/jellyfin-umac stays as a symlink because jellyfin.db stores
# that path (~62k rows). Time Machine datasets: see the shares in home-server.nix.

{ config, pkgs, lib, ... }@args:
let
  hostname = "umini";
  hostId = "28c80f12"; # head -c 8 /etc/machine-id
  krb5Enable = true;
  tailscaleEnable = true;
  tailnetName = "taild2340b.ts.net";
in {
  imports = [ ./home-server.nix ]; # hardware/umini.nix comes in via the flake

  homeServer = {
    pools = [ "z3" "z2" "z1" "z0" ];
    lanInterface = "enp1s0f0";
    mdnsAliases = [ "usrv" ];
  };

  system.stateVersion = "22.11"; # Did you read the comment?

  nix.settings.trusted-users = [ "root" "latb" ];
  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.settings.download-buffer-size = 268435456; # 256 MB; the 64 MB default warns on big closures

  # /boot is a 200 MB ESP; one kernel+initrd is ~45 MB
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 5;
  boot.loader.efi.canTouchEfiVariables = true;

  # hardware/umini.nix loads Broadcom's wl driver for the built-in Wi-Fi
  nixpkgs.config.permittedInsecurePackages = [
    "broadcom-sta-6.30.223.271-63-6.18.46"
    "broadcom-sta-6.30.223.271-59-6.18.31"
    "broadcom-sta-6.30.223.271-57-6.12.46"
    "broadcom-sta-6.30.223.271-57-6.12.48"
    "broadcom-sta-6.30.223.271-59-6.12.63"
  ];

# Thunderbolt support, see https://nixos.wiki/wiki/Thunderbolt
  services.hardware.bolt.enable = true;

  networking = {
    useDHCP = false;
    interfaces.enp1s0f0.useDHCP = true;

    hostName = hostname;
    hostId = hostId;
    nameservers = [ "1.1.1.1" ];
    search = [ tailnetName ];

    networkmanager.enable = true;
    # wired only: with Wi-Fi up, Plex advertised 10.23.1.128 (wlp2s0) as its
    # private address, so LAN clients could stream over Wi-Fi (2026-10-04)
    networkmanager.unmanaged = [ "wlp2s0" ];

    firewall.enable = true;
    firewall.allowPing = true;
  };

  services.tailscale.enable = tailscaleEnable;

  boot.kernel.sysctl = {
    # Note that inotify watches consume 1kB on 64-bit machines.
    # needed for syncthing
    "fs.inotify.max_user_watches" = 204800; # default: 8192
  };

  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.allowUnsupportedSystem = true;

  environment.systemPackages = with pkgs; [
    ncurses
    krb5
    git
    gnumake
    gcc
    fzf
    psmisc # things like killall
    lshw
    thunderbolt
    ethtool
    lm_sensors
    vim
    neovim
    curl
  ];

  programs.zsh.enable = true;

  # Rex personal server (home-manager `services.rex`, set in flake.nix): the
  # Rex docs say to run `loginctl enable-linger` once so it starts at boot and
  # survives logout; this is the declarative form.
  users.users.latb.linger = true;

  security.sudo = {
    wheelNeedsPassword = false;
    extraRules = [
      { users = [ "latb" ];
        commands = [ { command = "ALL"; options = [ "NOPASSWD" "SETENV" ]; } ];
      }
    ];
  };

  security.krb5 = {
    package = pkgs.krb5;
    enable = krb5Enable;
    settings = {
      libdefaults.default_realm = "FNAL.GOV";
      realms."FNAL.GOV" = {
        kdc = [
                "krb-fnal-fcc3.fnal.gov:88"
                "krb-fnal-2.fnal.gov:88"
                "krb-fnal-3.fnal.gov:88"
                "krb-fnal-1.fnal.gov:88"
                "krb-fnal-4.fnal.gov:88"
                "krb-fnal-enstore.fnal.gov:88"
                "krb-fnal-fg2.fnal.gov:88"
                "krb-fnal-cms188.fnal.gov:88"
                "krb-fnal-cms204.fnal.gov:88"
                "krb-fnal-d0online.fnal.gov:88"
                "krb-fnal-nova-fd.fnal.gov:88"
        ];
        master_kdc = "elmo.fermi.win.fnal.gov:88";
        admin_server = "krb-fnal-admin.fnal.gov";
        default_domain = "fnal.gov";
      };
      realms."CERN.CH" = {
        kdc = "cerndc.cern.ch:88";
        default_domain = "cern.ch";
        kpasswd_server = "afskrb5m.cern.ch";
        admin_server = "afskrb5m.cern.ch";
      };
    };
  };

  programs.mosh.enable = true;

  users.users.root.initialPassword = "root";
  # The fleet-wide shared key was retired 2026-10-19 (one key per machine now);
  # root logins go through Tailscale SSH, which needs no authorized key.
  users.users.root.openssh.authorizedKeys.keys = [ ];

  time.timeZone = "America/Chicago";

  i18n.defaultLocale = "en_US.UTF-8";

  services.syncthing = {
    enable = config.homeServer.pools != [ ]; # its folders are on the pools
    dataDir = "/home/latb/";
    user = "latb";
  };

  systemd.targets.sleep.enable = false;
  systemd.targets.suspend.enable = false;
  systemd.targets.hibernate.enable = false;
  systemd.targets.hybrid-sleep.enable = false;

  # Console screen blanking: no X, no display manager, nothing else owns the
  # screen. setterm's --powersave/--powerdown is what DPMS-offs the panel.
  boot.kernelParams = [
    "consoleblank=600"
  ];

  # Compressed swap in RAM ahead of the 4 G /.swapfile (hardware/umini.nix).
  # On 2026-12-03 the file was 3.4 G full of idle Jellyfin/Roon pages with
  # memory PSI at 0 — parked, not thrashing — but close to OOM headroom.
  # zstd packs such pages ~3:1, so a 4 G zram device (25 % of 16) costs at
  # most ~1.3 G of RAM when full. Priority 5 beats the file's -2, so the file
  # is only the overflow.
  zramSwap = {
    enable = true;
    algorithm = "zstd";
    memoryPercent = 25;
  };

  systemd.services = {
   console-blank = {
    description = "Console blanking and DPMS powerdown on tty1";
    wantedBy = [ "multi-user.target" ];
    after = [ "getty@tty1.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      # StandardInput=tty would wait forever for agetty to release the tty
      # (seen on upro 2026-09-17); open it as a plain file instead.
      StandardInput = "file:/dev/tty1";
      StandardOutput = "file:/dev/tty1";
      ExecStart = "${pkgs.util-linux}/bin/setterm --blank 10 --powersave powerdown --powerdown 15 --term linux";
    };
   };
   # Fans loud at odd hours (2026-10-17): log package temperature, fan speed
   # and load every 5 min to see when, and whether jellyfin's rescheduled scans
   # fixed it. One line per sample in /var/log/cputemp.log.
   cputemp-log = {
    description = "Log CPU temperature, fan speed and load";
    path = [ pkgs.lm_sensors pkgs.gawk pkgs.coreutils ];
    serviceConfig.Type = "oneshot";
    script = ''
      t=$(sensors | awk '/^Package id 0/ {print $4}')
      fan=$(cat /sys/devices/platform/applesmc.768/fan1_input 2>/dev/null || echo -)
      read -r l1 l5 l15 _ < /proc/loadavg
      echo "$(date +%FT%R) $t fan $fan load $l1 $l5 $l15" >> /var/log/cputemp.log
    '';
   };
  };

  systemd.timers.cputemp-log = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "*:0/5";
      AccuracySec = "10s";
    };
  };

  systemd.tmpfiles.rules = [
    # Turbo off (2026-10-19): the 14-year-old cooler lets the package hit its
    # 105 °C limit at load 2-4 with the fan at max (2.6M throttle events in 14
    # days). Base 2.3 GHz is plenty for a file/media server.
    "w /sys/devices/system/cpu/intel_pstate/no_turbo - - - - 1"
  ];
}
