# RETIRED 2026-12-31, kept until mid-January as the way back; the VM is now uvm.nix.
# Its clutter must not run beside the new one's.
# uvm: headless NixOS VM for Claude Code (and later clutter) on whichever Apple
# Silicon Mac runs it; pilot on ftop, 2026-12-21. The Mac side is uvm.yaml.
# Plan: ~/Notes/Claude/2026-12-21-nixos-vm-on-ftop-pilot-plan.md
#
# Rebuild with `make switch`, not a bare `nixos-rebuild switch`: that unmounts the
# Mac's folders, and the Makefile remounts them (REMOUNT there). They are gone for
# about a second, so stop whatever works in them first.
{ ... }:
let
  hostname = "uvm";
in {
  imports = [
    ./claude-vm.nix
    (import ./clutter.nix { live = true; lima = true; })
  ];
  system.stateVersion = "26.05"; # release of the image it was installed from

  networking.hostName = hostname;

  # Join once by hand: sudo tailscale up
  # accept-dns off: names go to Lima's resolver, which asks the Mac, and the Mac
  # knows both the .local names on the LAN and the tailnet.
  services.tailscale.enable = true;
  services.tailscale.extraSetFlags = [ "--ssh" "--accept-dns=false" ];

  # Lima itself logs in through sshd (key only, port forwarded to the Mac's
  # loopback). latb has an empty initial password, so no password logins.
  services.openssh = {
    enable = true;
    settings.PasswordAuthentication = false;
    settings.KbdInteractiveAuthentication = false;
    settings.PermitRootLogin = "no";
  };
  security.sudo.wheelNeedsPassword = false; # lima needs it
}
