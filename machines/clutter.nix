# clutter as a systemd service, imported by uvm.nix and uvm-lima.nix. It runs what `nix build`
# left in ~/clutter/result, so a new version
# is: nix build, then sudo systemctl restart clutter. No NixOS rebuild.
#
# live = false: offline test server on 8085 with the data copy in ~/clutter-test.
# live = true:  the real one on 8080 with ~/Sync/clutter. ONLY after clutter on lmini is
#               stopped: two servers would both write plays, marks and stores. Before that:
#               real tokens in tok.json, clutter.env, tidal-session.json moved in.
# lima: the folders are mounted by lima-init, not from fileSystems.
{ live, lima }:
{ lib, pkgs, ... }:
let
  home = "/home/latb";
  dir = "${home}/clutter";
  data = "${home}/Sync/clutter"; # the live data, a folder of the Mac's
in {
  systemd.services.clutter = {
    description = "clutter music library (${if live then "live, 8080" else "offline test, 8085"})";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    # lima-init mounts the Mac's folders, at boot and again after a `make switch`
    after = [ "network-online.target" ] ++ lib.optionals lima [ "lima-init.service" ];
    partOf = lib.optionals (live && lima) [ "lima-init.service" ];
    unitConfig.RequiresMountsFor = lib.optionals (live && !lima) [ data "${home}/Sync/AlbumsPlayed" ];
    unitConfig.ConditionPathExists = "${dir}/result/bin/clutter";
    startLimitIntervalSec = 0; # keep trying, e.g. until the folder is there

    # what the server and its helpers call (update-json, tidalauth, scripts/*.py)
    path = with pkgs; [ bash curl jq python3 openssh ];
    environment = {
      LANG = "C.UTF-8"; # without a UTF-8 locale the server stops at start
      # every store path follows HOME; ssh takes its keys from the real home regardless
      HOME = if live then home else "${home}/clutter-test";
    };

    serviceConfig = {
      User = "latb";
      Group = "users";
      WorkingDirectory = dir; # tok.json, clutter.env, cache/, static/
      ExecStart = "${dir}/result/bin/clutter ${if live then "8080" else "-o 8085"}";
      Restart = "on-failure";
      RestartSec = "10s";
      NoNewPrivileges = true;
      PrivateTmp = true;
    } // (if live then {
      # never on the empty folder underneath: what is written there would not sync
      ExecStartPre = "${pkgs.util-linux}/bin/mountpoint -q ${data}";
    } else {
      # the test server cannot reach the live data even if HOME were wrong
      InaccessiblePaths = "-${data}";
    });
  };
}
