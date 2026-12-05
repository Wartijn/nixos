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

    # Encrypted secrets, decrypted on the box at activation time. See SECRETS.md.
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      nixpkgs,
      disko,
      comin,
      sops-nix,
      ...
    }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      nixosConfigurations.homelab = nixpkgs.lib.nixosSystem {
        modules = [
          disko.nixosModules.disko
          comin.nixosModules.comin
          sops-nix.nixosModules.sops
          ./hosts/homelab
        ];
      };

      # `nix develop` gives you the tools for creating and editing secrets.
      devShells.${system}.default = pkgs.mkShell {
        packages = [
          pkgs.sops
          pkgs.age
          pkgs.ssh-to-age
        ];
      };

      # `nix fmt` formats all .nix files in the repo.
      formatter.${system} = pkgs.nixfmt-tree;

      # `nix flake check` (and CI) builds the full system.
      checks.${system}.homelab = self.nixosConfigurations.homelab.config.system.build.toplevel;
    };
}
