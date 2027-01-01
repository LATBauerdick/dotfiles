# Connectivity info for Linux VM

.PHONY: darwin lite

# Get the path to this Makefile and directory
MAKEFILE_DIR := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))

# The name of the nixosConfiguration in the flake. Defaults to this machine's
# short hostname (umini umac upro xmini x130314 ...); override with
# NIXNAME=<name> make switch
NIXNAME ?= $(shell hostname -s)
MACNAME ?= m1mac
# btalmac rpi lima

# Macs with their own darwinConfigurations.<hostname> (per-host split,
# 2026-09-26); every other Mac keeps the shared <MACNAME>.<USER> config.
DARWIN_HOSTS := lmini lair ltop
# Fermilab Macs keep their MDM hostname mac-<property number>; map it to the
# per-host config's nickname (case-folded: MDM may set it in upper case)
NIXNAME_LC := $(shell echo $(NIXNAME) | tr A-Z a-z)
DARWIN_ALIAS := $(if $(filter mac-144343,$(NIXNAME_LC)),fstu,$(if $(filter mac-149207,$(NIXNAME_LC)),fair,$(if $(filter mac-147779,$(NIXNAME_LC)),ftop,)))
DARWIN_TARGET := $(or $(DARWIN_ALIAS),$(if $(filter $(NIXNAME),$(DARWIN_HOSTS)),$(NIXNAME),$(MACNAME).$(USER)))

# nixpkgs 26.11 dropped x86_64-darwin, so the nix targets stop on an Intel Mac
# and point at `make lite`. sysctl, not `uname -m`: a Rosetta shell on Apple
# Silicon reports x86_64, but hw.optional.arm64 stays 1 (absent on Intel).
INTEL_MAC := $(if $(filter 1,$(shell sysctl -n hw.optional.arm64 2>/dev/null)),,$(filter Darwin,$(shell uname -s)))
NO_INTEL_MAC = @if [ -n "$(INTEL_MAC)" ]; then echo "Intel Mac: nixpkgs no longer supports x86_64-darwin - use  make lite" >&2; exit 1; fi

# upro (Asahi) reads Apple's peripheral firmware from /boot/vendorfw at eval
# time, which pure flake evaluation cannot see.
NIXOS_FLAGS := $(if $(filter upro,$(NIXNAME)),--impure,)

# ude only: run the rebuild in its own transient systemd unit, detached from
# the ssh session. With Tailscale SSH the session is a child of
# tailscaled.service, so a switch that restarts tailscaled kills the shell AND
# the rebuild running in it — seen on ude 2026-09-17 (units left stopped).
# ude has no console to fall back to; the other hosts do, so they run plainly.
# --pty/--pipe keep the output on the terminal, --wait keeps make blocking,
# --same-dir keeps the flake reference resolvable, --collect drops the unit
# afterwards. SUDO_UID/SUDO_USER are forwarded because libgit2 (nix's flake
# fetcher) only lets root read a repository owned by someone else when they
# match the owner.
DETACHED_HOSTS := ude
DETACHED := $(if $(filter $(DETACHED_HOSTS),$(NIXNAME)),systemd-run --unit=nixos-rebuild-$(NIXNAME) --pty --pipe --wait --collect --same-dir --setenv=PATH=$$PATH --setenv=SUDO_UID --setenv=SUDO_USER --setenv=SUDO_GID --quiet,)
# (no commas inside $(if …) — make would read them as argument separators)
DETACHED_HINT := $(if $(DETACHED),@echo "detached rebuild - if this ssh session drops: reconnect and run   journalctl -fu nixos-rebuild-$(NIXNAME)",@:)

# Licensed fonts are not in this (public) repo: their packages use requireFile,
# so each zip must be in the nix store before the build. They live in syncthing;
# --add-fixed is idempotent. A missing zip only warns here — the build then
# stops with the package's own message.
FONTS_DIR ?= $(HOME)/Sync/_software/fonts
STORE_FONTS := minion-pro-font.zip
ADD_FONTS = @for f in $(STORE_FONTS); do \
	  if [ -f "$(FONTS_DIR)/$$f" ]; then nix-store --add-fixed sha256 "$(FONTS_DIR)/$$f" >/dev/null; \
	  else echo "warning: $(FONTS_DIR)/$$f missing - its font package will not build" >&2; fi; done

# ltop and lmini only: a tool from a private repo. Not a flake input, because the rebuild
# runs as root, which has no GitHub key; this runs as the user, in the user's nix
# profile. Installs once; update with  nix profile upgrade kobo-book-downloader
KOBO_REPO := git+ssh://git@github.com/LATBauerdick/kobo-book-downloader
ADD_KOBO = @if [ -n "$(filter ltop lmini,$(DARWIN_TARGET))" ] && ! command -v kobo-book-downloader >/dev/null && [ ! -x "$$HOME/.nix-profile/bin/kobo-book-downloader" ]; then nix profile add "$(KOBO_REPO)" || echo "warning: kobo-book-downloader not installed (GitHub key or network?)" >&2; fi

darwin:
	$(NO_INTEL_MAC)
	$(ADD_FONTS)
	sudo darwin-rebuild switch --flake ".#$(DARWIN_TARGET)"
	$(ADD_KOBO)

# The same configs without nix (users/user/links.txt), CLI tools via mise.
# Re-runnable; see lite/install.sh.
lite:
	./lite/install.sh

home-manager:
	$(NO_INTEL_MAC)
	nix build ".#${MACNAME}.${USER}.activationPackage"
	# rm -rf /nix/var/nix/profiles/per-user/${USER}/profile
	./result/activate

# uvm-lima (Lima VM) only: a switch puts NixOS's own /etc/fstab back and so unmounts the Mac's
# folders, which lima-init had added; running it again remounts them (also when
# the switch failed). The folders are gone for about a second: stop anything
# working in them first.
REMOUNT := $(if $(filter uvm-lima,$(NIXNAME)),; rc=$$?; sudo systemctl restart lima-init; exit $$rc,)

switch:
	$(DETACHED_HINT)
	sudo $(DETACHED) nixos-rebuild switch --flake ".#${NIXNAME}" $(NIXOS_FLAGS)$(REMOUNT)

# Takes effect at the next boot
boot:
	sudo nixos-rebuild boot --flake ".#${NIXNAME}" $(NIXOS_FLAGS)

test:
	$(DETACHED_HINT)
	sudo $(DETACHED) nixos-rebuild test --flake ".#${NIXNAME}" $(NIXOS_FLAGS)$(REMOUNT)

update:
	nix flake update

build:
	$(NO_INTEL_MAC)
	nix build ".#${MACNAME}.bauerdic.activationPackage"

activate:
	./result/activate

# SSH options that are used. These aren't meant to be overridden but are
# reused a lot so we just store them up here.
SSH_OPTIONS=-o PubkeyAuthentication=no -o UserKnownHostsFile=/dev/null -o StrictHostKeyChecking=no

