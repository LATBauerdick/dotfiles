# lair — the private second boot on fair's disk (MacBook Air 13" M5, FNAL
# property 149207), installed 2026-11-29 into its own APFS volume group next to
# Fermilab's MDM-managed macOS. Not enrolled in MDM. Account latb, uid 6170 (the
# same uid as bauerdic in the other boot), home /Users/latb — the physical path.
#
# The name was the M2 Air's until it went to family on 2026-10-11; daily logs
# before 2026-11-29 that say "lair" mean that machine.
#
# Data shared with the other boot lives on the /share volume (share-volume.nix);
# ~/Sync, ~/Notes, ~/aiws, ~/Data, ~/Databases and ~/dotfiles link there, and
# syncthing's config is shared too, so both boots are the one syncthing device
# "fair". Set up with workstation/macs/setup-lair.md.
#
# Tailscale: the standalone GUI app, installed by hand (as on fair).

{ config, pkgs, lib, ... }:
{
  imports = [ ./share-volume.nix ];

  # merged with darwin/darwinCasks.nix
  homebrew.casks = [
    "claude-code"
    # needs macOS 27; the full name makes nix-darwin trust it (no `brew trust`)
    "stuible/tap/disbar"
  ];
}
