{
  description = "NixOS systems and Nix Config by LATBauerdick";
# see https://github.com/nix-community/home-manager/blob/master/docs/nix-flakes.adoc

  inputs = {
    utils.url = "github:numtide/flake-utils";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-25.11-darwin";
    # nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    # nixpkgs.url = "/home/bauerdic/nixpkgs"; # sudo git config --global --add safe.directory /home/bauerdic/nixpkgs

    nix-darwin.url = "github:nix-darwin/nix-darwin/master";
    # nix-darwin.url = "github:nix-darwin/nix-darwin/nix-darwin-26.11";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";

    # lix-module.url = "https://git.lix.systems/lix-project/nixos-module/archive/2.92.0-3.tar.gz";
    # lix-module.inputs.nixpkgs.follows = "nixpkgs";

    home-manager.url = "github:nix-community/home-manager/master";
    # home-manager.url = "github:nix-community/home-manager/release-25.11";
      # url = "/home/bauerdic/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    # nix-homebrew.url = "github:zhaofengli/nix-homebrew";

    nixvim.url = "github:nix-community/nixvim";
    nixvim.inputs.nixpkgs.follows = "nixpkgs";

    neovim-nightly-overlay.url = "github:nix-community/neovim-nightly-overlay";
    # Same tag as the image in machines/uvm.yaml; move both together.
    limainit.url = "github:nixos-lima/nixos-lima/v0.2.2";

    # Rex (superlogical.com/rex/docs/linux/installation.md, "Nix and NixOS"):
    # the vendor's flake, packaging the release binary. Linux servers only;
    # the Macs run Rex.app. Upgrade with `nix flake update rex`.
    rex.url = "https://pkgs.superlogical.com/rex/nix/snapshot.tar.gz";

    # Apple Silicon (Asahi) support for upro. If the Asahi kernel ever fails to
    # build against fresh unstable, drop the follows line to use the project's
    # tested nixpkgs pin instead.
    nixos-apple-silicon.url = "github:nix-community/nixos-apple-silicon";
    nixos-apple-silicon.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = {
    self,
    home-manager,
    nixpkgs,
    # lix-module,
    utils,
    nix-darwin,
    # nix-homebrew,
    nixvim,
    limainit,
    nixos-apple-silicon,
    ... }@inputs:
  let
    globalPkgsConfig = {
      allowUnfree = true;
    };
    localOverlay = _: _: { };
    overlays = import ./overlays.nix ++ [
##      inputs.neovim-nightly-overlay.overlays.default
    ];
    # overlay-roon = system: prev: final: {
      # roon-bridge = roon.packages.${system}.roon-bridge;
    # };
    pkgsForSystem = system: import nixpkgs {
      # overlay = [ localOverlay ];
      inherit system;
      overlays = [  # ( overlay-ohmyposh system )
                    # ( overlay-roon system )
                 ];
      config.allowUnfree = true;
    };

    mkMachine = name: { nixpkgs, home-manager, system, user, extraModules ? [], extraSpecialArgs ? {} }: nixpkgs.lib.nixosSystem rec {
      inherit system;
      modules = [
        ./hardware/${name}.nix
        ./machines/${name}.nix
        ./users/${user}/${user}.nix
        # lix-module.nixosModules.default
        home-manager.nixosModules.home-manager {
          # home-manager.useGlobalPkgs = true;
          home-manager.useUserPackages = true;
          home-manager.users.${user} = import ./users/user/home.nix {
            user = user;
            dir = "/home/${user}";
          };
          home-manager.extraSpecialArgs = extraSpecialArgs;
        }
        { nixpkgs.overlays = overlays; }
      ] ++ extraModules;
    };
    mkDarwin = { nixpkgs, home-manager, system, user, dir, extraModules ? [], extraSpecialArgs ? {} }:
      let darwinConfig = import ./darwin/darwin.nix { primaryUser = user; };
      in nix-darwin.lib.darwinSystem {
      inherit system;
      modules = [
        darwinConfig
        # lix-module.nixosModules.default
        # nix-homebrew.darwinModules.nix-homebrew {
        #   nix-homebrew = {
        #     enable = true;
        #     user=user;
        #     autoMigrate=true;
        #   };
        # }
        home-manager.darwinModules.home-manager {
          home-manager.users.${user} =
              import ./users/user/home.nix { user=user; dir=dir; };
          home-manager.sharedModules = [ nixvim.homeModules.nixvim ];
        # to fix some supposed bug in home-manager
          users.users."${user}".home = dir;
        }
      # { nixpkgs.overlays = import ./overlays.nix ++ [ ]; }
      ] ++ extraModules;
    };


  in utils.lib.eachSystem [ "x86_64-linux" "x86_64-darwin" "aarch64-darwin" "aarch64-linux" ] (system: rec {
      legacyPackages = pkgsForSystem system;
  }) // {
    # non-system suffixed items should go here
    overlay = localOverlay;

    # Headless VM under Lima on an Apple Silicon Mac; Mac side machines/uvm.yaml.
    # Rebuild with `make switch`, see machines/uvm.nix.
    nixosConfigurations.uvm-lima = mkMachine "uvm-lima" {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "aarch64-linux";
      user   = "latb";
      extraModules = [ limainit.nixosModules.lima {
        # Personal Rex server as the systemd user unit `rex`, as on umini below;
        # machines/uvm.nix sets linger, so it runs from boot.
        home-manager.sharedModules = [ inputs.rex.homeManagerModules.default ];
        home-manager.users.latb.services.rex.enable = true;
        home-manager.users.latb.programs.rex.sshGuard = false;
      }];
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };

    # The same VM on umac, an Intel machine, under libvirt.
    nixosConfigurations.uvm = mkMachine "uvm" {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "x86_64-linux";
      user   = "latb";
      extraModules = [{
        home-manager.sharedModules = [ inputs.rex.homeManagerModules.default ];
        home-manager.users.latb.services.rex.enable = true;
        home-manager.users.latb.programs.rex.sshGuard = false;
      }];
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };

    nixosConfigurations.fmini = mkMachine "fmini" {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "x86_64-linux";
      user   = "latb";
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };
    nixosConfigurations.fu = mkMachine "fu" {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "x86_64-linux";
      user   = "latb";
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };
    nixosConfigurations.umac = mkMachine "umac" {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "x86_64-linux";
      user   = "latb";
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
      # Rex server as on umini (see there); linger is in umac.nix
      extraModules = [{
        home-manager.sharedModules = [ inputs.rex.homeManagerModules.default ];
        home-manager.users.latb.services.rex.enable = true;
        home-manager.users.latb.programs.rex.sshGuard = false;
      }];
    };
    # umac in the role of the home server: same machine, with the disks (machines/usrv.nix)
    nixosConfigurations.usrv = mkMachine "usrv" {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "x86_64-linux";
      user   = "latb";
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
      extraModules = [{
        home-manager.sharedModules = [ inputs.rex.homeManagerModules.default ];
        home-manager.users.latb.services.rex.enable = true;
        home-manager.users.latb.programs.rex.sshGuard = false;
      }];
    };
    nixosConfigurations.umini = mkMachine "umini" {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "x86_64-linux";
      user   = "latb";
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
      # Personal Rex server as the systemd user unit `rex` (home-manager module,
      # per the Rex docs). Runs at boot because umini.nix sets linger for latb.
      # Do not also run `rex server install` here: it refuses existing units.
      extraModules = [{
        home-manager.sharedModules = [ inputs.rex.homeManagerModules.default ];
        home-manager.users.latb.services.rex.enable = true;
        # The ssh guard is in users/user/ssh/sshconfig (a plain dotfile link,
        # not programs.ssh), so the module's own copy is off.
        home-manager.users.latb.programs.rex.sshGuard = false;
      }];
    };

    # MacBook Pro 14" M1 Max (Asahi Linux). Firmware lives on the ESP
    # (/boot/vendorfw), which pure flake eval can't read:
    # nixos-rebuild switch --flake .#upro --impure
    nixosConfigurations.upro = mkMachine "upro" {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "aarch64-linux";
      user   = "latb";
      extraModules = [ nixos-apple-silicon.nixosModules.apple-silicon-support ];
      extraSpecialArgs = { # pass arguments
        withGUI = true;
        isDesktop = false;
      };
    };

    nixosConfigurations.ude = mkMachine "ude" {
      nixpkgs = nixpkgs;  
      home-manager = home-manager;
      system = "aarch64-linux";
      user   = "latb";
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };

    nixosConfigurations.rpi   = mkMachine "rpi" {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "aarch64-linux";
      user   = "bauerdic";
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };

    m1mac.latb = home-manager.lib.homeManagerConfiguration {
      pkgs = pkgsForSystem "aarch64-darwin";
      modules = [ ./users/user/home.nix ];
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };

    rpi.bauerdic = home-manager.lib.homeManagerConfiguration {
      # pkgs = nixpkgs.legacyPackages.aarch64-linux;
      pkgs = pkgsForSystem "aarch64-linux";
      modules = [ ./users/user/home.nix ];
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };
    intel.bauerdic = home-manager.lib.homeManagerConfiguration {
      pkgs = pkgsForSystem "x86_64-linux";
      modules = [ ./users/user/home.nix ];
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };

    bauerdic = self.homeConfigurations.bauerdic.activationPackage;
    defaultPackage.aarch64-darwin = self.bauerdic;

    lima.bauerdic = home-manager.lib.homeManagerConfiguration {
      pkgs = import nixpkgs {
        system = "aarch64-linux";
        config = { allowUnfree = true; };
      };
      modules = [ ./users/user/home.nix ];
    };

    # Build darwin flake using:
    # $ darwin-rebuild build --flake .#lair

    darwinConfigurations.m1mac.bauerdic = mkDarwin {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "aarch64-darwin";
      user   = "bauerdic";
      dir   =  "/home/bauerdic";
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };
 
    darwinConfigurations.m1mac.latb = mkDarwin {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "aarch64-darwin";
      user   = "latb";
      dir   =  "/home/latb";
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };
 
    # Per-host darwin configs (2026-09-26): a Mac with server duties gets its
    # own output so it can diverge from the shared m1mac.latb laptops. `make
    # darwin` picks it by hostname (DARWIN_HOSTS in the Makefile).
    darwinConfigurations.lmini = mkDarwin {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "aarch64-darwin";
      user   = "latb";
      # /Users/latb, not /home/latb (2026-10-05): home now lives on the Data
      # volume with /home -> Users (synthetic.conf). macOS sandbox profiles
      # expand home rules from NFSHomeDirectory without resolving symlinks, so
      # a /home/latb record vs the physical /Users/latb path gets every
      # sandboxed daemon (fileproviderd/iCloud Drive, secd, Safari, Mail…)
      # denied. /home/latb still resolves through the symlink.
      dir   =  "/Users/latb";
      extraModules = [ ./machines/lmini-darwin.nix ];
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };

    # The Mac Studio's Fermilab-managed boot (hostname mac-144343, tailnet fstu,
    # 2026-10-04); `make darwin` maps the hostname to it (Makefile).
    darwinConfigurations.fstu = mkDarwin {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "aarch64-darwin";
      user   = "bauerdic";
      dir   =  "/Users/bauerdic";
      extraModules = [ ./machines/fstu-darwin.nix ];
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };

    # The FNAL Mac that hosts the uvm VM (hostname mac-147779, ssh nickname
    # ftop; 2026-12-22); `make darwin` maps the hostname to it (Makefile).
    darwinConfigurations.ftop = mkDarwin {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "aarch64-darwin";
      user   = "bauerdic";
      dir   =  "/home/bauerdic";
      extraModules = [ ./machines/ftop-darwin.nix ];
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };

    # The FNAL MacBook Air M5 (hostname mac-149207, ssh nickname fair), set up
    # fresh 2026-11-24; `make darwin` maps the hostname to it (Makefile).
    darwinConfigurations.fair = mkDarwin {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "aarch64-darwin";
      user   = "bauerdic";
      dir   =  "/Users/bauerdic";
      extraModules = [ ./machines/fair-darwin.nix ];
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };

    # ltop: LATB's own MacBook Pro (2026-12-29); hostname ltop, so `make darwin`
    # picks it via DARWIN_HOSTS (Makefile).
    darwinConfigurations.ltop = mkDarwin {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "aarch64-darwin";
      user   = "latb";
      dir   =  "/Users/latb";
      extraModules = [ ./machines/ltop-darwin.nix ];
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };

    # lair: no machine; kept for the undecided second boot on fair (2026-12-29).
    darwinConfigurations.lair = mkDarwin {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "aarch64-darwin";
      user   = "latb";
      dir   =  "/Users/latb";
      extraModules = [ ./machines/lair-darwin.nix ];
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };

    darwinConfigurations.btalmac = mkDarwin {
      nixpkgs = nixpkgs;
      home-manager = home-manager;
      system = "aarch64-darwin";
      user   = "btal";
      dir    = "/Users/btal";
      extraSpecialArgs = { # pass arguments
        withGUI = false;
        isDesktop = true;
      };
    };

    # No x86_64-darwin configuration: nixpkgs 26.11 dropped Intel Macs.
    # lbook (the last one) runs the same dotfiles without nix: `make lite`.

    # Expose the package set, including overlays, for convenience.
    # darwinPackages = self.darwinConfigurations."lair".pkgs;
  };
}
