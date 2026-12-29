# uvm: headless NixOS VM for Claude Code (and later clutter) on whichever Apple
# Silicon Mac runs it; pilot on ftop, 2026-12-21. The Mac side is uvm.yaml.
# Plan: ~/Notes/Claude/2026-12-21-nixos-vm-on-ftop-pilot-plan.md
#
# Rebuild with `make switch`, not a bare `nixos-rebuild switch`: that unmounts the
# Mac's folders, and the Makefile remounts them (REMOUNT there). They are gone for
# about a second, so stop whatever works in them first.
{ pkgs, ... }:
let
  hostname = "uvm";
in {
  imports = [ ./clutter.nix ];
  system.stateVersion = "26.05"; # release of the image it was installed from

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.settings.trusted-users = [ "root" "latb" ];
  nix.gc = { automatic = true; dates = "weekly"; options = "--delete-older-than 14d"; };
  nixpkgs.config.allowUnfree = true;

  networking.hostName = hostname;
  networking.firewall.enable = true;
  # clutter: 8080 live, 8085 test; from the tailnet only
  networking.firewall.interfaces."tailscale0".allowedTCPPorts = [ 8080 8085 ];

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

  programs.zsh.enable = true;
  # Claude Code comes from its own installer (~/.local/bin, updates itself;
  # nixpkgs lags): a generic Linux binary, which needs a loader from nix-ld. So
  # does whatever the Claude app installs for its SSH sessions.
  programs.nix-ld.enable = true;
  # Pushes to GitHub go over SSH (key in ~/.ssh) even where the remote is https;
  # fetches stay https, so public repos need no key. In /etc/gitconfig, since
  # ~/.gitconfig is shared by all machines.
  programs.git = {
    enable = true;
    config.url."git@github.com:".pushInsteadOf = "https://github.com/";
  };
  # One agent for all of latb's logins; ~/.ssh/config has AddKeysToAgent, so the
  # first ssh or push asks for the passphrase and later ones don't, until the
  # agent drops the key 8 hours after it was loaded.
  programs.ssh.startAgent = true;
  programs.ssh.agentTimeout = "8h";
  # Host keys, so that ssh works without a first-connection question. fstu's is
  # from the tailnet's own record (tailscale status --json, sshHostKeys).
  programs.ssh.knownHosts.fstu = {
    hostNames = [ "fstu" "fstu.taild2340b.ts.net" ];
    publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJe6ke+pcX6Y1mojHsPILdNRTfWb+3nDeXoBQLYTPQvZ";
  };
  # umini's too, and the same as umini presents (2026-12-29).
  programs.ssh.knownHosts.umini = {
    hostNames = [ "umini" "umini.taild2340b.ts.net" ];
    publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJL7319UPmLzdfY6NJXXEhCEnrJh+81RLjvjdZbycTGo";
  };
  # ftop's is from lmini's known_hosts.
  programs.ssh.knownHosts.ftop = {
    hostNames = [ "ftop" "mac-147779" "mac-147779.taild2340b.ts.net" ];
    publicKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINNp2OetAB9UsiRRQSn9LzccFS6oh1gv5QjmBpapkRsY";
  };
  environment.systemPackages = with pkgs; [
    bubblewrap # Claude Code's sandbox: bubblewrap + socat
    socat
    gnumake
    gcc # nvim plugins compile on install: telescope-fzf-native, treesitter parsers
    curl
    vim
  ];

  users.users.latb.linger = true; # user services run without a login
  systemd.tmpfiles.rules = [
    # parent of a mount point; systemd would create it owned by root
    "d /home/latb/Sync 0755 latb users -"
    # /Users/latb/... paths in the workspace and its notes resolve here too
    "d /Users 0755 root root -"
    "L+ /Users/latb - - - - /home/latb"
  ];

  time.timeZone = "America/Chicago";
  i18n.defaultLocale = "en_US.UTF-8";
}
