# ftop — FNAL Mac (property 147779), Fermilab-managed macOS. OS hostname
# mac-147779; the Makefile maps it to this config. Account bauerdic, home
# /home/bauerdic. Until 2026-12-22 it ran the shared m1mac.bauerdic config.
#
# It hosts the NixOS VM uvm (machines/uvm.yaml, uvm.nix), which must come back by
# itself after a restart.

{ config, pkgs, lib, ... }:
let
  # Lima's directory for the instance
  vmDir = "${config.users.users.bauerdic.home}/.lima/uvm";
in
{
  imports = [ ./apps-volume.nix ];

  environment.systemPackages = [ pkgs.lima ];

  # merged with darwin/darwinCasks.nix
  homebrew.casks = [
    # needs macOS 27; the full name makes nix-darwin trust it (no `brew trust`)
    "stuible/tap/disbar"
  ];

  # Start uvm at boot, once FileVault is unlocked; no login needed. Replaces
  # `limactl autostart enable --condition=boot uvm` (use one or the other):
  # - that plist runs a fixed /nix/store/…-lima-…/bin/.limactl-wrapped, which is
  #   gone after a Lima upgrade and nix.gc; this one follows the flake;
  # - nix-darwin waits for /nix to be mounted (wait4path), Lima's does not.
  # A daemon, not an agent: macOS lets launchd daemons reach the local network
  # without asking (Apple TN3179). Started by an agent at login, uvm could not
  # reach the players, Jellyfin or lmini.local (2026-12-22).
  # No KeepAlive, as in Lima's: `limactl stop uvm` stays stopped. Start again with
  #   sudo launchctl kickstart system/org.nixos.lima-uvm
  # A `make darwin` that brings a new Lima restarts the VM.
  #
  # /home is not there yet when launchd starts this (2026-12-22: "Unable to create
  # stdout directory … Read-only file system", exit 78, no second try). So no path
  # under it in serviceConfig: the script waits for it and opens the log itself.
  #
  # A VM that was cut off (power loss, a hard restart of the Mac) leaves its pid
  # files. If the number belongs to another program after the restart, Lima 2.2.0
  # refuses to start ("vz driver is running but host agent is not", 2026-12-22);
  # so they are removed unless that process is uvm's host agent. Lima 2.3 has a
  # recovery of its own.
  #
  # Restarting the Mac with uvm running cuts it off, whatever is set here: macOS
  # ends the VM's own process (com.apple.Virtualization.VirtualMachine) within
  # milliseconds of the SIGTERM to this service (2026-12-22, unified log), so no
  # shutdown over ssh or newer Lima gets there in time. Before a planned restart:
  #   limactl stop uvm
  launchd.daemons.lima-uvm = {
    script = ''
      until [ -d ${vmDir} ]; do /bin/sleep 1; done
      cd ${vmDir} || exit 1
      exec >>lima-uvm.log 2>&1
      echo "$(/bin/date) starting uvm"
      for f in ha.pid vz.pid; do
        [ -f $f ] || continue
        case "$(/bin/ps -ww -p "$(/bin/cat $f)" -o command= 2>/dev/null)" in
          *limactl*hostagent*uvm*) ;;
          *) echo "removing stale $f ($(/bin/cat $f))"; /bin/rm -f $f ;;
        esac
      done
      exec ${pkgs.lima}/bin/limactl start uvm --foreground
    '';
    serviceConfig = {
      UserName = "bauerdic";
      RunAtLoad = true;
      ExitTimeOut = 60; # for `make darwin` and bootout; launchd allows no more
    };
  };

  # Never sleep, also with nobody logged in: ftop's sleep timer is 30 minutes and
  # Amphetamine holds it off only while bauerdic is logged in, so after a restart
  # uvm would go to sleep with the Mac. As on fstu (see fstu-darwin.nix). -s holds
  # only on AC power. It also keeps ftop awake with the lid closed, without
  # Amphetamine or an external display (seen 2026-12-29).
  launchd.daemons.caffeinate = {
    serviceConfig = {
      ProgramArguments = [ "/usr/bin/caffeinate" "-s" ];
      RunAtLoad = true;
      KeepAlive = true;
    };
  };
}
