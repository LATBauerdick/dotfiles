# lair — placeholder for a future personal laptop (LATB, 2026-12-29): the common
# Mac setup with the private account latb, home /Users/latb (the physical path).
# No such machine exists now. Name the next one lair and `make darwin` picks this
# config by hostname (DARWIN_HOSTS in the Makefile).
#
# Set it up with workstation/macs/setup-fair.md, as latb and without the Fermilab
# parts, and with a syncthing identity of its own.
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
