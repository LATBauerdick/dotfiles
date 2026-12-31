# Macs whose ~/Applications is a symlink to another place: /apps/Applications
# on lmini, fair and ftop, /home/Applications on fstu. Homebrew puts new casks
# there instead of its default /Applications, which every other Mac (ltop)
# uses. Casks pinned with args.appdir in darwin/darwinCasks.nix keep their own
# place.
{ ... }:
{
  # brew run from a shell
  environment.variables.HOMEBREW_CASK_OPTS = "--appdir=~/Applications";
  # brew bundle in `make darwin`: runs under sudo, does not see the variable
  homebrew.caskArgs.appdir = "~/Applications";
}
