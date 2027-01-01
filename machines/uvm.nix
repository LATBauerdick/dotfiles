# uvm: the VM for Claude Code and clutter on umac (libvirt), since 2026-12-31. Before, it
# ran on ftop: uvm-lima.nix. The host's side is uvm2-host.nix; libvirt still calls it uvm2.
# Plan: ~/Notes/Claude/2026-12-31-uvm-to-umac.md
{ pkgs, ... }:
{
  imports = [
    ./claude-vm.nix
    (import ./clutter.nix { live = true; lima = false; })
  ];
  system.stateVersion = "26.11";

  networking.hostName = "uvm";
  networking.useDHCP = true; # on the home LAN through umac's bridge

  # Join once from the console: sudo tailscale up --ssh --qr
  # Tailscale SSH is the only way in besides umac's `virsh console`.
  services.tailscale.enable = true;
  services.tailscale.extraSetFlags = [ "--ssh" ];
  services.openssh.enable = false;

  # the players' .local names, which on ftop the Mac looks up
  services.avahi = { enable = true; nssmdns4 = true; };

  # sudo asks for the password here, unlike in uvm-lima, where Lima needs it without;
  # Claude works in this VM. Only clutter's service goes without.
  security.sudo.extraRules = [{
    users = [ "latb" ];
    commands = map (verb: {
      command = "/run/current-system/sw/bin/systemctl ${verb} clutter";
      options = [ "NOPASSWD" ];
    }) [ "restart" "stop" "start" ];
  }];

  # clutter's update-json and the workspace scripts start with #!/bin/bash, which NixOS
  # doesn't have; on ftop it was there, and without it clutter's refreshes failed
  systemd.tmpfiles.rules = [ "L+ /bin/bash - - - - ${pkgs.bash}/bin/bash" ];

  zramSwap.enable = true;
  # so that `virsh shutdown` and umac's own shutdown end it cleanly
  services.qemuGuest.enable = true;
}
