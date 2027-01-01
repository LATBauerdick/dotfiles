# uvm2: the VM for Claude Code and clutter on umac (libvirt), to replace uvm on ftop.
# The host's side is uvm2-host.nix. uvm2 is the name until the switch, then it is uvm.
# Plan: ~/Notes/Claude/2026-12-31-uvm-to-umac.md
{ pkgs, ... }:
{
  imports = [
    ./claude-vm.nix
    (import ./clutter.nix { live = false; lima = false; }) # live = true only after uvm's is stopped
  ];
  system.stateVersion = "26.11";

  networking.hostName = "uvm2";
  networking.useDHCP = true; # on the home LAN through umac's bridge

  # Join once from the console: sudo tailscale up --ssh --qr
  # Tailscale SSH is the only way in besides umac's `virsh console`.
  services.tailscale.enable = true;
  services.tailscale.extraSetFlags = [ "--ssh" ];
  services.openssh.enable = false;

  # the players' .local names, which on ftop the Mac looks up
  services.avahi = { enable = true; nssmdns4 = true; };

  # sudo asks for the password here, unlike on uvm, where Lima needs it without;
  # Claude works in this VM. Only clutter's service goes without.
  security.sudo.extraRules = [{
    users = [ "latb" ];
    commands = map (verb: {
      command = "/run/current-system/sw/bin/systemctl ${verb} clutter";
      options = [ "NOPASSWD" ];
    }) [ "restart" "stop" "start" ];
  }];

  zramSwap.enable = true;
  # so that `virsh shutdown` and umac's own shutdown end it cleanly
  services.qemuGuest.enable = true;
}
