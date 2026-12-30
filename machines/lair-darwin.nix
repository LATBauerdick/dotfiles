# lair — no machine now. The personal laptop this was kept for became ltop
# (2026-12-29, machines/ltop-darwin.nix).
#
# The name before: the M2 Air, given to family on 2026-10-11; then a private
# second boot on fair's disk (2026-11-29, workstation/macs/setup-lair.md), sharing
# fair's /share volume and syncthing identity. Whether that boot is pursued is
# undecided; it would need `imports = [ ./share-volume.nix ];` here again.

{ config, pkgs, lib, ... }:
{
  # merged with darwin/darwinCasks.nix
  homebrew.casks = [
    "claude-code"
    # needs macOS 27; the full name makes nix-darwin trust it (no `brew trust`)
    "stuible/tap/disbar"
  ];
}
