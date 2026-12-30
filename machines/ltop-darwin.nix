# ltop — LATB's own MacBook Pro 14" PROLED (M5 Pro, 48 GB / 1 TB, bought
# 2026-12-29). Private: no MDM. Account latb (uid 6170, gid 80 as on lmini),
# home /Users/latb, the physical path; first admin btal. `make darwin` picks
# this config by hostname (DARWIN_HOSTS in the Makefile). Setup guide:
# workstation/macs/setup-ltop.md.
#
# The name belonged to a private second boot on ftop (2026-10-27), now gone.
#
# Tailscale is the standalone GUI app, as on lmini: it can use an exit node. No
# inbound ssh: Remote Login stays off on a laptop that travels.

{ config, pkgs, lib, ... }:
{
  # merged with darwin/darwinCasks.nix
  homebrew.casks = [
    "claude-code"
    # needs macOS 27; the full name makes nix-darwin trust it (no `brew trust`)
    "stuible/tap/disbar"
    "tailscale-app"
    "zoom"
  ];
}
