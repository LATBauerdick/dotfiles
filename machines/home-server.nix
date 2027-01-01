# home-server.nix — the home server's disks and services, shared by the machines that
# can hold the role (2026-12-31; taken out of umini.nix, where they ran until then).
#
# One setting decides who is the server: `homeServer.pools`.
#   [ ]      prepared only: ZFS, the pinned user numbers and the kernel settings are
#            there, none of the services run
#   a list   these pools are imported and every service below starts
# NEVER list the pools on two machines at once. Each machine's own things (network,
# boot, sudo, syncthing, swap) stay in its own file.
# Plan for the move from umini to umac: ~/Notes/Claude/2026-12-31-umini-to-usrv-plan.md
#
# All hosts run the same OpenZFS: do NOT `zpool upgrade`, or the disks can't go back.
# By hand on a new server, once:
#   sudo smbpasswd -a latb
#   sudo tailscale set --advertise-exit-node --advertise-routes=10.23.1.0/24,10.23.30.0/24
#   (then approve both in the admin page)
#   sudo tailscale serve --bg --https=8443 http://127.0.0.1:8083     # calibre-web

{ config, pkgs, lib, ... }:
let
  cfg = config.homeServer;
  active = cfg.pools != [ ];
  lan = cfg.lanInterface;
  media = cfg.mediaName;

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

  # Role names announced over mDNS in addition to the hostname, so clients
  # (Infuse on the Apple TV, Finder, Arq) can use e.g. usrv.local and keep
  # working when the server role moves to another machine — move this list
  # with it (at cutover: [ "usrv" ], and remove it from upro.nix). Plain-DNS
  # `usrv` is a UniFi local DNS record on the gateway.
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
  }) cfg.mdnsAliases);

  # The services' files are on the pools or get copied over, so their owners must have
  # the same numbers everywhere (umini's, 2026-12-31). plex 193 and deluge 83 are fixed
  # by NixOS itself. NixOS would silently give one number to two users, so a check
  # below refuses the switch when one is already taken on the machine.
  ids = {
    jellyfin = { uid = 990; gid = 988; }; # already umac's numbers until 2026-09
    roon-server = { uid = 993; gid = 992; };
    slimserver = { uid = 986; gid = 989; };
    calibre-web = { uid = 987; gid = 985; };
  };
in {
  imports = [ ../pkgs/plex.nix ];

  options.homeServer = {
    pools = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "z3" "z2" "z1" "z0" ];
      description = "ZFS pools attached to this machine. Empty: none of the services run.";
    };
    lanInterface = lib.mkOption {
      type = lib.types.str;
      description = "Interface with the home LAN's address; sshd (for Arq) and SMB open there.";
    };
    mediaName = lib.mkOption {
      type = lib.types.str;
      default = "umini";
      description = "Suffix of the datasets z3/d/plex-<name> and z3/d/jellyfin-<name>.";
    };
    mdnsAliases = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Further .local names for the server; not its own host name.";
    };
    arcMaxGiB = lib.mkOption {
      type = lib.types.int;
      default = 6;
      description = "Upper limit of the ZFS cache.";
    };
  };

  config = lib.mkMerge [
  { # prepared: on every machine that may become the server
    boot.initrd.supportedFilesystems = [ "zfs" ];
    boot.supportedFilesystems = [ "zfs" ];
    boot.zfs.forceImportRoot = false; # root is ext4; never force-import (26.11 default)
    services.udev.extraRules = ''
      ACTION=="add|change", KERNEL=="sd[a-z]*[0-9]*|mmcblk[0-9]*p[0-9]*|nvme[0-9]*n[0-9]*p[0-9]*", ENV{ID_FS_TYPE}=="zfs_member", ATTR{../queue/scheduler}="none"
    ''; # zfs already has its own scheduler
    boot.kernelParams = [
      # OWC Mercury Elite Pro Quad (1e91:a4a7): UAS aborts + device resets on the
      # z0 disks under load — on upro (scrub suspended z3, 2026-09-26) and again
      # at umini's boot (2026-10-04), different cables and hosts. Run the boxes
      # as plain usb-storage (BOT) instead of UAS; the JMicron box already is.
      "usb-storage.quirks=1e91:a4a7:u"
      # Cap the ARC at 6 GiB of 16. Uncapped it reached 11.6 G (2026-10-10), and
      # the fragmentation left the ThunderBay's AHCI probe without an order-5 page.
      "zfs.zfs_arc_max=${toString (cfg.arcMaxGiB * 1073741824)}"
    ];
    users.users = lib.mapAttrs (name: id: {
      inherit (id) uid;
      group = name;
      isSystemUser = true;
    }) ids;
    users.groups = lib.mapAttrs (_: id: { inherit (id) gid; }) ids;
    system.preSwitchChecks.homeServerIds = ''
      bad=0
      check() { # passwd|group number name
        local have
        have=$(${pkgs.getent}/bin/getent "$1" "$2" | ${pkgs.coreutils}/bin/cut -d: -f1) || true
        if [ -n "$have" ] && [ "$have" != "$3" ]; then
          echo "home-server.nix: $1 number $2 is for $3, but $have has it here" >&2
          bad=1
        fi
        have=$(${pkgs.getent}/bin/getent "$1" "$3" | ${pkgs.coreutils}/bin/cut -d: -f3) || true
        if [ -n "$have" ] && [ "$have" != "$2" ]; then
          echo "home-server.nix: $1 $3 should have number $2, but has $have here" >&2
          bad=1
        fi
      }
      ${lib.concatStrings (lib.mapAttrsToList (name: id: ''
        check passwd ${toString id.uid} ${name}
        check group ${toString id.gid} ${name}
      '') ids)}
      [ "$bad" = 0 ]
    '';
    nixpkgs.config.allowUnfree = true;
    nixpkgs.config.plex.plexname = media;
  }
  (lib.mkIf active {
  boot.zfs.extraPools = cfg.pools;

  networking.firewall = {
# ports for services (slimserver, roon ARC, plex, deluge web).
# SMB (445/139) is not here: it is opened on the LAN and tailnet interfaces
# only, next to sshd's rule below.
    allowedTCPPorts = [ 53 3389 9000 3483 32400 55000 55002 3000 ];
    allowedTCPPortRanges = [ { from = 9330; to = 9339; }
                                      { from = 30000; to = 30010; }
# Lyrion's ShairTunes2W plugin (2026-12-19): every Squeezelite player is an
# AirPlay target. Its RTSP/RTP ports are ephemeral unless the plugin's
# "port base" is set; it is set to 6000 (range 100) in Lyrion's settings.
                                      { from = 6000; to = 6099; }
    ];
# open firewall ports for mosh; 6000-6099 for ShairTunes2W's audio (see above)
    allowedUDPPortRanges = [ { from = 60001; to = 61000; }
                                      { from = 6000; to = 6099; }
    ];
    allowedUDPPorts = [ 53 137 1383 3483 55000 9003 ];
  };

  services.tailscale.useRoutingFeatures = "server"; # exit node and LAN routes

  boot.kernel.sysctl = {
    "net.ipv4.conf.all.forwarding" = true;
    "net.ipv6.conf.all.forwarding" = true;
# On WAN, allow IPv6 autoconfiguration and tempory address use.
    "net.ipv6.conf.${lan}.accept_ra" = 2;
    "net.ipv6.conf.${lan}.autoconf" = 1;
  };

  environment.systemPackages = with pkgs; [
    jellyfin
    jellyfin-web
    jellyfin-ffmpeg
    lzop
    smartmontools # smartctl; behind USB bridges add -d sat
    mbuffer
    sanoid
    pv
    usbutils
  # To make SMB mounting easier on the command line
    cifs-utils
  ];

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
  networking.firewall.interfaces.${lan}.allowedTCPPorts = [ 22 445 139 ];
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 445 ];
  # lmini's ArqAgent key (~/.ssh/arq_umini, no passphrase — ArqAgent runs as
  # root): file transfer only. Replaces arq_lstu, lost with lmini's disk on
  # 2026-10-04. internal-sftp, not the store path, which changes on rebuild.
  users.users.latb.openssh.authorizedKeys.keys = [
    ''restrict,command="internal-sftp" ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICArs02DwrfZNXdYSal3YkTBTBvMtGEsI8Vng1iLPqg6 arq-lmini''
  ];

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
    enable = true;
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

  systemd.services = aliasUnits // {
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
   calibre-web.serviceConfig.ReadWritePaths = lib.mkIf calibreWebEnable (lib.mkForce [ ]);
   # syncthing replaces metadata.db by rename and calibre-web keeps reading the
   # old file, so restart it after a sync. The sleep debounces a burst of
   # edits: the path unit does not re-trigger while this is still running.
   calibre-web-reload = lib.mkIf calibreWebEnable {
    description = "Restart calibre-web after metadata.db changed";
    serviceConfig.Type = "oneshot";
    script = ''
      sleep 60
      ${pkgs.systemd}/bin/systemctl try-restart calibre-web.service
    '';
   };
  };

  systemd.paths.calibre-web-reload = lib.mkIf calibreWebEnable {
    wantedBy = [ "paths.target" ];
    pathConfig.PathChanged = "${calibreLibrary}/metadata.db";
  };

  systemd.tmpfiles.rules = lib.optionals jellyfinEnable [
    # jellyfin's database stores library and metadata paths as
    # /var/lib/jellyfin/... (umac's hand-made symlink) and as
    # /data/jellyfin-umac/... (the dataset's name until 2026-11-14). dataDir
    # points at the pool directly; these two links keep the stored paths valid.
    "L+ /var/lib/jellyfin - - - - /data/jellyfin-${media}/jellyfin"
    # plain L, not L+: never replaces what is there, so it is a no-op while the
    # old dataset is still mounted at this path
    "L /data/jellyfin-umac - - - - /data/jellyfin-${media}"
  ];

  services.pulseaudio.enable = false;

  services.plex.enable = plexEnable;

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
    enable = jellyfinEnable;
    openFirewall = true;
    # Dataset z3/d/jellyfin-<mediaName> mounts at /data/jellyfin-<mediaName>
    dataDir = "/data/jellyfin-${media}/jellyfin";
  };

  # calibre-web: browser reader + OPDS (/opds) for the MyBooks library,
  # tailnet only. Books are added and edited in desktop calibre, never here,
  # so uploading and conversion stay off (conversion would pull in all of
  # calibre and load the CPU). Users, shelves and reading state live in
  # /var/lib/calibre-web/app.db, outside the synced folder.
  # Published once by hand (persists in tailscaled state):
  #   tailscale serve --bg --https=8443 http://127.0.0.1:8083
  # First login admin/admin123 — change it.
  services.calibre-web = {
    enable = calibreWebEnable;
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
  })
  ];
}
