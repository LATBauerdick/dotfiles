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
  environment.systemPackages = [ pkgs.lima ];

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
  launchd.daemons.lima-uvm = {
    script = ''
      exec ${pkgs.lima}/bin/limactl start uvm --foreground
    '';
    serviceConfig = {
      UserName = "bauerdic";
      RunAtLoad = true;
      ExitTimeOut = 90; # time for NixOS to shut down (default 20 s, then SIGKILL)
      WorkingDirectory = vmDir;
      StandardOutPath = "${vmDir}/launchd.stdout.log";
      StandardErrorPath = "${vmDir}/launchd.stderr.log";
    };
  };

  # Never sleep, also with nobody logged in: ftop's sleep timer is 30 minutes and
  # Amphetamine holds it off only while bauerdic is logged in, so after a restart
  # uvm would go to sleep with the Mac. As on fstu (see fstu-darwin.nix). -s holds
  # only on AC power, and does not stop a laptop sleeping when its lid is closed.
  launchd.daemons.caffeinate = {
    serviceConfig = {
      ProgramArguments = [ "/usr/bin/caffeinate" "-s" ];
      RunAtLoad = true;
      KeepAlive = true;
    };
  };
}
