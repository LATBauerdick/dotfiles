# usrv: the home server, on umac (hardware/usrv.nix). The same machine as umac.nix, with
# umini's disks attached and under the name that stays when the hardware changes.
#
# ⚠️ Switch to it only on the day of the move, once umini has exported the pools and has
# `pools = [ ]`: ~/Notes/Claude/2026-12-31-umini-to-usrv-plan.md
# The first time `make boot NIXNAME=usrv` and a restart; later the name is found by itself.
# Going back: export the pools, `make boot NIXNAME=umac`.
{ ... }:
{
  imports = [ ./umac.nix ];

  networking.hostName = "usrv"; # .local too, so umini must have given up that alias
  homeServer.pools = [ "z3" "z2" "z1" "z0" ];
}
