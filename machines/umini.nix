# umini — Mac mini Late 2012 (Macmini6,2, i7-3615QM, 16 GB), NixOS.
# The home ZFS/media server before umac (until ~2023); takes the role back from
# upro (decided 2026-10-03: upro and lstu are FNAL property, umini is private).
# Rebuilt 2026-10-04 from upro.nix's server half on umac.nix's x86 base.
#
# Migration notes (do these at cutover, not before). Runbook pattern:
# ~/Notes/Claude/2026-09-19-umac-to-upro-cutover-runbook.md
#  - zfsPools starts EMPTY; flip to the full list once the enclosures are
#    attached. Export every pool on upro first: a cleanly exported pool imports
#    here without -f. All hosts run OpenZFS 2.4.4 — do NOT `zpool upgrade`, so
#    the pools can still go back to upro or umac.
#  - delete the stub dirs under /data (left from 2025) BEFORE the pool mounts
#    over them; an empty deluge ssl/ stub is what crashed deluged on upro.
#  - plex/jellyfin datasets were renamed -umac -> -umini on 2026-11-14
#    (z3/d/plex-umini, z3/d/jellyfin-umini); /data/jellyfin-umac stays as a
#    symlink because jellyfin.db stores that path (~62k rows).
#  - syncthing: copy upro's ~/.config/syncthing (identity OMJXHGY) over umini's
#    own (YNPSBSG, retired) with the service stopped on both.
#  - tailscale: routes + exit node move from upro at cutover
#    (tailscaleRoutingServer below, then approve in the admin console).
#  - samba users need `sudo smbpasswd -a latb` once on this machine.
#  - the tm and tm-ltop (Time Machine) shares need datasets z3/tm and z1/tm-ltop
#    created by hand first; see the shares at the bottom.

{ config, pkgs, lib, ... }@args:
let
  hostname = "umini";
  hostId = "28c80f12"; # head -c 8 /etc/machine-id
  plexEnable = true;
  jellyfinEnable = true;
  delugeEnable = true; # moved lmini -> umini 2026-10-04 (was on lmini since 09-26, upro before)
  calibreWebEnable = true; # since 2026-10-30, read-only view of the MyBooks library
  calibreLibrary = "/sync/mybooks/MyBooks/MyBooks";
  roonEnable = true; # Roon subscription renewed 2026-11-14; state in /var/lib/roon-server
  # Lyrion Music Server (nixpkgs still calls it slimserver), 2026-12-13: trial as
  # Roon's successor for the Pi/Squeezelite players and the Transporter. Web UI
  # and JSON-RPC on :9000, players on 3483 (both already open below). State in
  # /var/lib/slimserver. Media folders and the TIDAL plugin are set in its web UI.
  lyrionEnable = true;
  krb5Enable = true;
  tailscaleEnable = true;
  tailscaleRoutingServer = true; # since the 2026-10-04 cutover; upro is off
  tailnetName = "taild2340b.ts.net";

  zfsPools = [ "z3" "z2" "z1" "z0" ]; # force-imported 2026-10-04 (upro could not export: z2 suspended)
  # plex, jellyfin and syncthing keep their state/folders on the pools; they
  # start only once pools are listed
  poolsAttached = zfsPools != [ ];

  # Role names announced over mDNS in addition to the hostname, so clients
  # (Infuse on the Apple TV, Finder, Arq) can use e.g. usrv.local and keep
  # working when the server role moves to another machine — move this list
  # with it (at cutover: [ "usrv" ], and remove it from upro.nix). Plain-DNS
  # `usrv` is a UniFi local DNS record on the gateway.
  mdnsAliases = [ "usrv" ];
  aliasUnits = lib.listToAttrs (map (alias: lib.nameValuePair "avahi-alias-${alias}" {
    description = "mDNS alias ${alias}.local for this host";
    after = [ "avahi-daemon.service" "network-online.target" ];
    requires = [ "avahi-daemon.service" ];
    wants = [ "network-online.target" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      Restart = "always";
      RestartSec = 10;
    };
    script = ''
      ip=$(${pkgs.iproute2}/bin/ip -4 -o route get 1.1.1.1 | ${pkgs.gawk}/bin/awk '{ for (i = 1; i <= NF; i++) if ($i == "src") print $(i+1) }')
      [ -n "$ip" ] || { echo "no default-route address yet"; exit 1; }
      exec ${pkgs.avahi}/bin/avahi-publish-address -R ${alias}.local "$ip"
    '';
  }) mdnsAliases);
in {
  imports =
    [ # hardware scan results imported via hardware/umini.nix in the flake
      ../pkgs/plex.nix
    ];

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
# ports for services (slimserver, roon ARC, plex, deluge web).
# SMB (445/139) is not here: it is opened on the LAN and tailnet interfaces
# only, next to sshd's rule below.
    firewall.allowedTCPPorts = [ 53 3389 9000 3483 32400 55000 55002 3000 ];
    firewall.allowedTCPPortRanges = [ { from = 9330; to = 9339; }
                                      { from = 30000; to = 30010; }
# Lyrion's ShairTunes2W plugin (2026-12-19): every Squeezelite player is an
# AirPlay target. Its RTSP/RTP ports are ephemeral unless the plugin's
# "port base" is set; it is set to 6000 (range 100) in Lyrion's settings.
                                      { from = 6000; to = 6099; }
    ];
# open firewall ports for mosh; 6000-6099 for ShairTunes2W's audio (see above)
    firewall.allowedUDPPortRanges = [ { from = 60001; to = 61000; }
                                      { from = 6000; to = 6099; }
    ];
    firewall.allowedUDPPorts = [ 53 137 1383 3483 55000 9003 ];
  };

  services.tailscale.enable = tailscaleEnable;
  services.tailscale.useRoutingFeatures =
    if tailscaleRoutingServer then "server" else "client";
# prefs persist in tailscaled state; at cutover run once
#   tailscale up --ssh --accept-routes --advertise-exit-node --advertise-routes=10.23.1.0/24,10.23.30.0/24

  boot.kernel.sysctl = {
    "net.ipv4.conf.all.forwarding" = true;
    "net.ipv6.conf.all.forwarding" = true;
# On WAN, allow IPv6 autoconfiguration and tempory address use.
    "net.ipv6.conf.enp1s0f0.accept_ra" = 2;
    "net.ipv6.conf.enp1s0f0.autoconf" = 1;
    # Note that inotify watches consume 1kB on 64-bit machines.
    # needed for syncthing
    "fs.inotify.max_user_watches" = 204800; # default: 8192
  };

  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.allowUnsupportedSystem = true;

  environment.systemPackages = with pkgs; [
    jellyfin
    jellyfin-web
    jellyfin-ffmpeg

    ncurses
    krb5
    git
    gnumake
    gcc
    fzf
    psmisc # things like killall
    lshw
    lzop
    smartmontools # smartctl; behind USB bridges add -d sat
    mbuffer
    sanoid
    pv
    usbutils
    thunderbolt
    ethtool
    lm_sensors
    vim
    neovim
    curl
  # To make SMB mounting easier on the command line
    cifs-utils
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

  # OpenSSH on the LAN only, for Arq's SFTP backups from lmini (2026-10-04,
  # LATB). Interactive access stays Tailscale SSH: tailscaled answers port 22
  # on the tailnet itself, and the firewall opens 22 on the Ethernet only.
  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = false;
    settings.KbdInteractiveAuthentication = false;
    settings.PermitRootLogin = "no";
    # Arq's SSH library offers only non-etm MACs ("no matching MAC found");
    # allow the two SHA-2 ones next to NixOS's etm defaults (2026-10-04)
    settings.Macs = [
      "hmac-sha2-512-etm@openssh.com" "hmac-sha2-256-etm@openssh.com" "umac-128-etm@openssh.com"
      "hmac-sha2-512" "hmac-sha2-256"
    ];
    openFirewall = false;
  };
  # sshd LAN-only; SMB on the LAN and the tailnet only (2026-10-11)
  networking.firewall.interfaces.enp1s0f0.allowedTCPPorts = [ 22 445 139 ];
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 445 ];
  # lmini's ArqAgent key (~/.ssh/arq_umini, no passphrase — ArqAgent runs as
  # root): file transfer only. Replaces arq_lstu, lost with lmini's disk on
  # 2026-10-04. internal-sftp, not the store path, which changes on rebuild.
  users.users.latb.openssh.authorizedKeys.keys = [
    ''restrict,command="internal-sftp" ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICArs02DwrfZNXdYSal3YkTBTBvMtGEsI8Vng1iLPqg6 arq-lmini''
  ];

  programs.mosh.enable = true;

  users.users.root.initialPassword = "root";
  # The fleet-wide shared key was retired 2026-10-19 (one key per machine now);
  # root logins go through Tailscale SSH, which needs no authorized key.
  users.users.root.openssh.authorizedKeys.keys = [ ];

  time.timeZone = "America/Chicago";

  i18n.defaultLocale = "en_US.UTF-8";

  # off until cutover: umini's own 2023 identity (YNPSBSG) must not sync;
  # at cutover it is replaced by upro's (OMJXHGY), see notes up top
  services.syncthing = {
    enable = poolsAttached;
    dataDir = "/home/latb/";
    user = "latb";
  };

# zfs setup — pools stay on upro until cutover; see migration notes up top
  boot.initrd.supportedFilesystems = [ "zfs" ];
  boot.supportedFilesystems = [ "zfs" ];
  services.udev.extraRules = ''
    ACTION=="add|change", KERNEL=="sd[a-z]*[0-9]*|mmcblk[0-9]*p[0-9]*|nvme[0-9]*n[0-9]*p[0-9]*", ENV{ID_FS_TYPE}=="zfs_member", ATTR{../queue/scheduler}="none"
  ''; # zfs already has its own scheduler
  boot.zfs.extraPools = zfsPools;
  boot.zfs.forceImportRoot = false; # root is ext4; never force-import (26.11 default)

  # Snapshots of the syncthing datasets: short-term undo next to the master
  # copy, and the source of fmini's off-site history (fmini pulls them with
  # syncoid and keeps them far longer). Kept short because the z3 mirror is small
  # and snapshots pin deleted data; the one monthly exists only so fmini has
  # monthlies to keep. latb holds `zfs allow` send rights on z3/s for that pull.
  # The syncthing (z3/s) and service (z3/d) datasets moved from z0 to the small
  # z3 mirror on 2026-11-08 (zfs send -R, snapshots kept, mountpoints /sync and
  # /data unchanged): active data on z3, static media on the big pools.
  # The DEVONthink sync stores are left out: they are ephemeral transport, and
  # the databases themselves are versioned on lmini (Time Machine) and off-site
  # (Arq -> fmini).
  # Plan: ~/Notes/Claude/2026-10-06-backup-structure-plan.md
  # Disk health. smartd watches every disk and runs a weekly short self-test
  # (Sun 03:00); no long tests, which take a day on big disks behind USB and
  # collide with scrubs. -d sat: the pool disks sit behind USB/Thunderbolt SATA
  # bridges that smartd cannot autodetect (also correct for native SATA under
  # libata). By hand: smartctl -a -d sat /dev/sdX
  services.smartd = {
    enable = true;
    autodetect = true;
    defaults.autodetected = "-a -d sat -o on -S on -n standby,q -s S/../../7/03";
  };

  services.sanoid = {
    enable = poolsAttached;
    templates.undo = {
      hourly = 24; daily = 7; monthly = 1; yearly = 0;
      autosnap = true; autoprune = true;
    };
    templates.ignore = { autosnap = false; autoprune = false; };
    # Archive tier pulled by fmini into z4/z5 (2026-10-10). Mostly static, so
    # snapshots cost ~nothing; they give fmini history to keep (30 d / 36 m)
    # instead of only syncoid's latest marker.
    templates.archive = {
      hourly = 0; daily = 7; monthly = 3; yearly = 0;
      autosnap = true; autoprune = true;
    };
    datasets = {
      "z1/p" = { useTemplate = [ "archive" ]; recursive = true; };
      "z3/s" = {
        useTemplate = [ "undo" ];
        recursive = true;
        processChildrenOnly = true;
      };
    } // lib.genAttrs
      (map (d: "z3/s/${d}") [ "dtsync" "dtpsync" "dtasync" ])
      (_: { useTemplate = [ "ignore" ]; })
    // lib.genAttrs
      ((map (d: "z1/${d}") [ "m/musicorigs" "m/musicjohannes" "m/musicam" "m/music" "m/classical" "m/opera" ])
       # Else: z1 -> z3 (2026-11-07) -> z0 (2026-11-08); static, so on the big disks
       ++ (map (d: "z0/${d}") [ "Else/Aperture" "Else/Picture-else"
                                 "Else/Applications-Else" "Else/Stuff" "Else/VMs" "Else/RootData" ])
       # hirez, audiobooks: moved z1 -> z0 2026-11-08 and backed up from then on
       ++ (map (d: "z0/${d}") [ "m/hirez" "m/audiobooks" ])
       # Roon's own backups (02:00 every 2 days, 10 kept); the live database
       # in /var/lib/roon-server is on the root disk, so these are its only copy.
       # Pulled by fmini since 2026-11-15.
       ++ [ "z3/d/roon" ])
      (_: { useTemplate = [ "archive" ]; });
  };

  systemd.targets.sleep.enable = false;
  systemd.targets.suspend.enable = false;
  systemd.targets.hibernate.enable = false;
  systemd.targets.hybrid-sleep.enable = false;

  # Console screen blanking: no X, no display manager, nothing else owns the
  # screen. setterm's --powersave/--powerdown is what DPMS-offs the panel.
  boot.kernelParams = [
    "consoleblank=600"
    # OWC Mercury Elite Pro Quad (1e91:a4a7): UAS aborts + device resets on the
    # z0 disks under load — on upro (scrub suspended z3, 2026-09-26) and again
    # at umini's boot (2026-10-04), different cables and hosts. Run the boxes
    # as plain usb-storage (BOT) instead of UAS; the JMicron box already is.
    "usb-storage.quirks=1e91:a4a7:u"
    # Cap the ARC at 6 GiB of 16. Uncapped it reached 11.6 G (2026-10-10), and
    # the fragmentation left the ThunderBay's AHCI probe without an order-5 page.
    "zfs.zfs_arc_max=6442450944"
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

  systemd.services = aliasUnits // {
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
   # libtorrent 2.0 mmaps the torrent files, so deluged's RSS is mostly page
   # cache (peak 7.4 G). On 2026-10-10 that plus a seed swapped umini to a
   # standstill. MemoryHigh is soft: the kernel reclaims deluged first, no kill.
   deluged.serviceConfig.MemoryHigh = lib.mkIf delugeEnable "2G";
   # same soft cap for Lyrion: a library scan can grow, and umini is memory-bound
   slimserver.serviceConfig.MemoryHigh = lib.mkIf lyrionEnable "1G";
   # "Restart server" in Lyrion's web page (asked for after every plugin
   # install) just exits; without this the server stayed down (2026-12-13).
   slimserver.serviceConfig.Restart = lib.mkIf lyrionEnable "always";
   slimserver.serviceConfig.RestartSec = lib.mkIf lyrionEnable 3;
   # calibre-web must never write metadata.db: the desktop calibre on a Mac
   # owns it and syncthing would turn a second writer into conflict copies.
   # The files are latb 644, so the calibre-web user can't write anyway; this
   # also drops the library from the module's ReadWritePaths.
   calibre-web.serviceConfig.ReadWritePaths = lib.mkIf (calibreWebEnable && poolsAttached) (lib.mkForce [ ]);
   # syncthing replaces metadata.db by rename and calibre-web keeps reading the
   # old file, so restart it after a sync. The sleep debounces a burst of
   # edits: the path unit does not re-trigger while this is still running.
   calibre-web-reload = lib.mkIf (calibreWebEnable && poolsAttached) {
    description = "Restart calibre-web after metadata.db changed";
    serviceConfig.Type = "oneshot";
    script = ''
      sleep 60
      ${pkgs.systemd}/bin/systemctl try-restart calibre-web.service
    '';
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

  systemd.paths.calibre-web-reload = lib.mkIf (calibreWebEnable && poolsAttached) {
    wantedBy = [ "paths.target" ];
    pathConfig.PathChanged = "${calibreLibrary}/metadata.db";
  };

  systemd.tmpfiles.rules = [
    # Turbo off (2026-10-19): the 14-year-old cooler lets the package hit its
    # 105 °C limit at load 2-4 with the fan at max (2.6M throttle events in 14
    # days). Base 2.3 GHz is plenty for a file/media server.
    "w /sys/devices/system/cpu/intel_pstate/no_turbo - - - - 1"
  ] ++ lib.optionals (jellyfinEnable && poolsAttached) [
    # jellyfin's database stores library and metadata paths as
    # /var/lib/jellyfin/... (umac's hand-made symlink) and as
    # /data/jellyfin-umac/... (the dataset's name until 2026-11-14). dataDir
    # points at the pool directly; these two links keep the stored paths valid.
    "L+ /var/lib/jellyfin - - - - /data/jellyfin-umini/jellyfin"
    # plain L, not L+: never replaces what is there, so it is a no-op while the
    # old dataset is still mounted at this path
    "L /data/jellyfin-umac - - - - /data/jellyfin-umini"
  ];

  services.pulseaudio.enable = false;

  nixpkgs.config.plex.plexname = hostname; # plex data dataset is z3/d/plex-umini; rename both or neither
  services.plex.enable = plexEnable && poolsAttached;

  services.deluge = {
    enable = delugeEnable;
    # dataset z3/d/deluge; same path as on lmini, so torrents resume as they are
    dataDir = "/data/deluge";
    web.enable = delugeEnable;
    web.openFirewall = delugeEnable;
  };

  services.roon-server = {
    enable = roonEnable;
    openFirewall = roonEnable;
  };

  services.slimserver.enable = lyrionEnable;
  # ShairTunes2W (AirPlay into Lyrion, 2026-12-19) runs a prebuilt helper,
  # Bin/shairport_helper-linux-x86_64, that dlopens libssl/libcrypto. Its "-static"
  # build cannot load them at all ("Cannot load SSL libraries"); the dynamic one
  # needs a loader at /lib64 and OpenSSL where it can find them: nix-ld gives both.
  programs.nix-ld = lib.mkIf lyrionEnable {
    enable = true;
    libraries = [ pkgs.openssl ];
  };

  nixpkgs.config.allowUnfreePredicate = pkg: builtins.elem (lib.getName pkg) [
      "roon-server"
      "unrar"
  ];

  # mDNS, avahi
  services.avahi = { enable = true;
    nssmdns4 = true;
    publish = {
      enable = true;
      addresses = true;
      domain = true;
      hinfo = true;
      userServices = true;
      workstation = true;
    };
    extraServiceFiles = {
      smb = ''
        <?xml version="1.0" standalone='no'?><!--*-nxml-*-->
        <!DOCTYPE service-group SYSTEM "avahi-service.dtd">
        <service-group>
          <name replace-wildcards="yes">%h</name>
          <service>
            <type>_smb._tcp</type>
            <port>445</port>
          </service>
        </service-group>
      '';
      # advertises the tm share as a Time Machine destination, so it shows up
      # in System Settings; tmutil setdestination works without it
      timemachine = ''
        <?xml version="1.0" standalone='no'?><!--*-nxml-*-->
        <!DOCTYPE service-group SYSTEM "avahi-service.dtd">
        <service-group>
          <name replace-wildcards="yes">%h</name>
          <service>
            <type>_adisk._tcp</type>
            <txt-record>sys=waMa=0,adVF=0x100</txt-record>
            <txt-record>dk0=adVN=tm,adVF=0x82</txt-record>
            <txt-record>dk1=adVN=tm-ltop,adVF=0x82</txt-record>
          </service>
        </service-group>
      '';
    };
  };

  services.jellyfin = {
    enable = jellyfinEnable && poolsAttached;
    openFirewall = true;
    # Dataset z3/d/jellyfin-umini mounts at /data/jellyfin-umini
    dataDir = "/data/jellyfin-umini/jellyfin";
  };
  # The dataset is owned by umac's dynamic jellyfin ids 990/988, pinned on upro
  # too. Both free on umini (checked 2026-10-04), so no chown -R is needed.
  users.users.jellyfin = lib.mkIf (jellyfinEnable && poolsAttached) { uid = 990; };
  users.groups.jellyfin = lib.mkIf (jellyfinEnable && poolsAttached) { gid = 988; };

  # calibre-web: browser reader + OPDS (/opds) for the MyBooks library,
  # tailnet only. Books are added and edited in desktop calibre, never here,
  # so uploading and conversion stay off (conversion would pull in all of
  # calibre and load the CPU). Users, shelves and reading state live in
  # /var/lib/calibre-web/app.db, outside the synced folder.
  # Published once by hand (persists in tailscaled state):
  #   tailscale serve --bg --https=8443 http://127.0.0.1:8083
  # First login admin/admin123 — change it.
  services.calibre-web = {
    enable = calibreWebEnable && poolsAttached;
    listen = { ip = "127.0.0.1"; port = 8083; };
    options = {
      inherit calibreLibrary;
      enableBookUploading = false;
      enableBookConversion = false;
    };
  };

# SMB file sharing
  services.gvfs.enable = true;
  services.samba = { enable = true;
    openFirewall = false; # ports opened per interface (LAN, tailscale0) above
    # You will still need to set up the user accounts to begin with:
    # $ sudo smbpasswd -a latb
    settings = {
      global = {
        security = "user";
        # Second layer behind the firewall: localhost, the LAN, the tailnet
        # (100.64/10 and its IPv6 ULA) and IPv6 link-local; nothing else.
        "hosts allow" = "127. 10.23.1. 100.64.0.0/10 ::1 fd7a:115c:a1e0::/48 fe80::/10";
        "hosts deny" = "ALL";
        # Mac clients (Samba vfs_fruit recommendations). Until 2026-10-11 only
        # [tm] loaded fruit, so media/sync/arq were served to Finder without
        # the Apple extensions (AppleDouble ._ files, slow listings). Global
        # now; it must be on every share for the AAPL negotiation to stick.
        "vfs objects" = "catia fruit streams_xattr";
        "fruit:metadata" = "stream";
        "fruit:model" = "MacSamba";
        "fruit:posix_rename" = "yes";
        "fruit:veto_appledouble" = "no";
        "fruit:nfs_aces" = "no";
        "fruit:wipe_intentionally_left_blank_rfork" = "yes";
        "fruit:delete_empty_adfiles" = "yes";
      };
      homes = {
        browseable = "no";  # note: each home will be browseable; the "homes" share will not.
        "read only" = "no";
        "guest ok" = "no";
      };
      media = {
        path = "/media";
        browseable = "yes";
        "read only" = "no";
        "guest ok" = "no";
        "create mask" = "0644";
        "directory mask" = "0755";
        "force user" = "latb";
        "force group" = "users";
      };
      sync = {
        path = "/sync";
        browseable = "yes";
        "read only" = "no";
        "guest ok" = "no";
        "create mask" = "0644";
        "directory mask" = "0755";
        "force user" = "latb";
        "force group" = "users";
      };
      arq = {
        path = "/arq";
        browseable = "yes";
        "read only" = "no";
        "guest ok" = "no";
        "create mask" = "0644";
        "directory mask" = "0755";
        "force user" = "latb";
        "force group" = "users";
      };
      # Time Machine for lmini (2026-10-05). Dataset z3/tm, created by hand:
      #   zfs create -o mountpoint=/tm -o quota=400G -o compression=lz4 z3/tm
      #   chown latb:users /tm
      # z3 was the only pool with room then and also holds Arq: one pool, two backups.
      # The size cap here matches the zfs quota, so Time Machine prunes old
      # backups instead of hitting a full disk. Raised 400G -> 600G on
      # 2026-10-06 when /Volumes/dt (DEVONthink databases, 161 G, ~4-5 G/day
      # of rewritten metadata) joined the backup: `zfs set quota=600G z3/tm`.
      tm = {
        path = "/tm";
        "valid users" = "latb";
        browseable = "yes";
        "read only" = "no";
        "guest ok" = "no";
        "force user" = "latb";
        "force group" = "users";
        "vfs objects" = "catia fruit streams_xattr";
        "fruit:aapl" = "yes";
        "fruit:metadata" = "stream";
        "fruit:time machine" = "yes";
        "fruit:time machine max size" = "600G";
      };
      # Time Machine for ltop (2026-12-30), a share of its own so the two Macs
      # cannot crowd each other out. On z1, which has room since its 14 TB disks;
      # z3 is the 3 TB pair and also holds /sync, the originals. Not snapshotted
      # and not pulled by fmini. Created by hand, quota a little above the cap:
      #   zfs create -o mountpoint=/tm-ltop -o quota=550G -o compression=lz4 z1/tm-ltop
      #   chown latb:users /tm-ltop
      tm-ltop = {
        path = "/tm-ltop";
        "valid users" = "latb";
        browseable = "yes";
        "read only" = "no";
        "guest ok" = "no";
        "force user" = "latb";
        "force group" = "users";
        "vfs objects" = "catia fruit streams_xattr";
        "fruit:aapl" = "yes";
        "fruit:metadata" = "stream";
        "fruit:time machine" = "yes";
        "fruit:time machine max size" = "500G";
      };
    };
  };

}
