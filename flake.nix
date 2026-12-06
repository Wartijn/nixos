{
  description = "Home lab: NixOS on an Intel N100 mini PC";

  inputs = {
    # Stable release branch. Bump to the next release (e.g. nixos-27.05) in a PR.
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

    # Declarative disk partitioning, used at install time and for the fileSystems config.
    disko.url = "github:nix-community/disko";
    disko.inputs.nixpkgs.follows = "nixpkgs";

    # Pull-based deploys: the box polls this repo and switches to new commits on main.
    comin.url = "github:nlewo/comin";
    comin.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      nixpkgs,
      disko,
      comin,
      ...
    }:
    let
      system = "x86_64-linux";
    in
    {
      nixosConfigurations.homelab = nixpkgs.lib.nixosSystem {
        modules = [
          disko.nixosModules.disko
          comin.nixosModules.comin
          ./hosts/homelab
        ];
      };

      # `nix fmt` formats all .nix files in the repo.
      formatter.${system} = nixpkgs.legacyPackages.${system}.nixfmt-tree;

      # `nix flake check` (and CI) builds the full system.
      checks.${system}.homelab = self.nixosConfigurations.homelab.config.system.build.toplevel;
    };
}
