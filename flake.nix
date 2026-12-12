{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";

    impermanence.url = "github:nix-community/impermanence";
    sops-nix = {
      url = "github:mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    hardware.url = "github:nixos/nixos-hardware";

    devenv = {
      url = "github:cachix/devenv";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    niri = {
      url = "github:epireyn/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sharry = {
      url = "github:eikek/sharry";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    calibre-web-nextgen = {
      url = "github:new-usemame/Calibre-Web-NextGen";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };

    stylix = {
      url = "github:nix-community/stylix/release-26.11";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    wakatime-lsp = {
      url = "github:mrnossiom/wakatime-lsp";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    xdp-termfilepickers = {
      url = "github:Guekka/xdg-desktop-portal-termfilepickers";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    yazi-plugins = {
      url = "github:yazi-rs/plugins";
      flake = false;
    };

    yazi-compress = {
      url = "github:KKV9/compress.yazi";
      flake = false;
    };

    yazi-hexyl = {
      url = "github:Reledia/hexyl.yazi";
      flake = false;
    };

    yazi-what-size = {
      url = "github:pirafrank/what-size.yazi";
      flake = false;
    };

    yazi-flexoki-light = {
      url = "github:gosxrgxx/flexoki-light.yazi";
      flake = false;
    };

    yazi-flexoki-dark = {
      url = "github:gosxrgxx/flexoki-dark.yazi";
      flake = false;
    };
  };

  # what will be produced (i.e. the build)
  outputs = {
    self,
    devenv,
    nixpkgs,
    home-manager,
    ...
  } @ inputs: let
    forEachSystem = nixpkgs.lib.genAttrs ["aarch64-linux" "x86_64-linux"];
    forEachPkgs = f: forEachSystem (sys: f nixpkgs.legacyPackages.${sys});
    domainModule = import ./domain.nix;

    mkNixos = host: system:
      nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = {
          inherit (self) inputs outputs;
          inherit domainModule;
        };
        modules = [
          ./hosts/${host}
        ];
      };

    mkHome = host: system:
      home-manager.lib.homeManagerConfiguration {
        pkgs = import nixpkgs {
          inherit system;
          config.allowUnfree = true;
          overlays = builtins.attrValues self.overlays;
        };
        extraSpecialArgs = {
          inherit (self) inputs outputs;
          inherit domainModule;
        };
        modules =
          [
            ./home/edgar/${host}.nix
            {
              # NixOS applies the impermanence mounts; this output manages only user files.
              myHome.impermanence.enable = nixpkgs.lib.mkForce false;
            }
          ]
          ++ nixpkgs.lib.optionals (builtins.elem host ["deimos" "hestia" "morpheus"]) [
            inputs.niri.homeModules.niri
            {programs.niri.enable = true;}
          ];
      };
  in {
    formatter = forEachPkgs (pkgs: pkgs.alejandra);

    packages = forEachSystem (system:
      import ./pkgs {
        pkgs = nixpkgs.legacyPackages.${system};
        inherit system;
      });

    nixosModules = import ./modules/nixos;
    homeManagerModules = import ./modules/home-manager;

    overlays = import ./overlays {inherit inputs;};

    devShells = forEachPkgs (pkgs:
      import ./shell.nix {
        inherit pkgs devenv inputs;
      });

    nixosConfigurations = {
      horus = mkNixos "horus" "aarch64-linux";
      hestia = mkNixos "hestia" "x86_64-linux";
      deimos = mkNixos "deimos" "x86_64-linux";
      pluto = mkNixos "pluto" "x86_64-linux";
    };

    homeConfigurations = {
      "edgar@horus" = mkHome "horus" "aarch64-linux";
      "edgar@hestia" = mkHome "hestia" "x86_64-linux";
      "edgar@deimos" = mkHome "deimos" "x86_64-linux";
      "edgar@pluto" = mkHome "pluto" "x86_64-linux";
      "edgar@morpheus" = mkHome "morpheus" "x86_64-linux";
    };
  };
}
