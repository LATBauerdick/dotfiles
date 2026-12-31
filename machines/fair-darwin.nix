# fair — MacBook Air 13" M5 (FNAL property 149207), Fermilab-managed macOS.
# OS hostname MAC-149207 is pinned by MDM (the Makefile maps it to this
# config); tailnet node mac-149207, ssh nickname fair. Account bauerdic, home
# /Users/bauerdic — the physical path, as on lmini and fstu: macOS sandbox
# profiles take NFSHomeDirectory literally, and the Claude app refuses to trust
# repos under /home. No /home link here at all.
#
# Set up from scratch 2026-11-24 after the espresso-spill repair, with
# workstation/macs/setup-fair.md. Until then fair ran the shared
# m1mac.bauerdic config (home /home/bauerdic), which ftop used until 2026-12-22.
#
# Managed by Fermilab, which this config does not fight: FileVault, macOS
# updates and the hostname are MDM's.
#
# Tailscale: the standalone GUI app, installed by hand before nix (so not a
# cask here: brew refuses an app that is already in /Applications). The app
# can use an exit node but cannot serve Tailscale SSH, so there is no inbound
# ssh; fair is maintained from a Claude session on fair itself.

{ config, pkgs, lib, ... }:
{
  # /share, the data volume shared with the second boot lair (2026-11-29)
  imports = [ ./share-volume.nix ./apps-volume.nix ];

  # merged with darwin/darwinCasks.nix
  homebrew.casks = [
    "claude-code"
    # needs macOS 27; the full name makes nix-darwin trust it (no `brew trust`)
    "stuible/tap/disbar"
  ];

  # Pinned in the Dock, as on lmini (darwin/darwin.nix's list is empty, so a
  # switch clears what was pinned by hand). Built with mac/build.sh of the
  # clutter repository: shows an album from the TIDAL app in clutter.
  system.defaults.dock.persistent-apps = [ "/Users/bauerdic/Applications/Open in clutter.app" ];
}
