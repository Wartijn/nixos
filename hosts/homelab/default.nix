{ lib, pkgs, ... }:
let
  username = "martijn";

  # Public SSH key(s) allowed to log in as ${username}. Password login over SSH is disabled.
  sshKeys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAII6gx8H7oRLM7u5D/Hk/8AbF6JSNqUpKZ5WiFLtEjTIg"
    # YubiKey (FIDO2): needs the key plugged in and a touch to log in.
    "sk-ssh-ed25519@openssh.com AAAAGnNrLXNzaC1lZDI1NTE5QG9wZW5zc2guY29tAAAAIDmxQYCRyNEAHcZijl7XDbDx98wnihp2v9tesen/bsK9AAAAC3NzaDptYXJ0aWpu yubikey-main"
  ];
in
{
  imports = [
    ./disk-config.nix
    ./hardware-configuration.nix
    ./secrets.nix
    ./syncthing.nix
  ];

  assertions = [
    {
      assertion = sshKeys != [ ];
      message = "Add your public SSH key to sshKeys in hosts/homelab/default.nix before installing.";
    }
  ];

  # --- Boot ---------------------------------------------------------------
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 10; # keep the ESP from filling up
  boot.loader.efi.canTouchEfiVariables = true;

  # --- Basics -------------------------------------------------------------
  networking.hostName = "homelab";
  time.timeZone = "Europe/Malta";
  i18n.defaultLocale = "en_US.UTF-8";

  # Compressed swap in RAM; the N100 box has limited memory and no swap partition.
  zramSwap.enable = true;

  # Firmware updates for the mini PC (`fwupdmgr update`).
  services.fwupd.enable = true;

  # Intel iGPU: VA-API / Quick Sync for hardware video transcoding (Jellyfin etc.).
  hardware.graphics = {
    enable = true;
    extraPackages = [ pkgs.intel-media-driver ];
  };

  # --- Network ------------------------------------------------------------
  # NetworkManager handles Ethernet (DHCP, automatic) and Wi-Fi.
  networking.networkmanager.enable = true;

  # --- Network access -----------------------------------------------------
  # Firewall is on by default; only SSH, mDNS and Tailscale are opened below,
  # plus Syncthing in syncthing.nix.
  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
    };
  };

  # Reach the box as `homelab.local` on the LAN without knowing its IP.
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    settings.publish = {
      disable-publishing = false;
      publish-addresses = true;
    };
  };

  # Tailscale: reach the box from your phone/laptop from anywhere, as `homelab`
  # (MagicDNS) or its 100.x address. After deploying, log it in once with
  # `sudo tailscale up` and open the printed URL. The login is kept in
  # /var/lib/tailscale, so it survives reboots and rebuilds.
  services.tailscale = {
    enable = true;
    openFirewall = true; # UDP 41641, for direct (non-relayed) connections
  };

  # Everything on the box is reachable over the tailnet, so services you add later
  # (Jellyfin etc.) work from your phone without opening ports on the LAN.
  # Only devices in your tailnet can reach this interface.
  networking.firewall.trustedInterfaces = [ "tailscale0" ];

  # --- Users --------------------------------------------------------------
  users.users.${username} = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "networkmanager" # manage Wi-Fi with nmcli/nmtui without sudo
    ];
    openssh.authorizedKeys.keys = sshKeys;
  };

  # Key-only SSH, so sudo doesn't ask for a password. This also lets you run
  # `nixos-rebuild --target-host` from another machine. Set a password with
  # `passwd` after install if you want to log in at a monitor as ${username}.
  security.sudo.wheelNeedsPassword = false;

  # --- Nix ----------------------------------------------------------------
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    trusted-users = [ "@wheel" ];
    auto-optimise-store = true;
  };
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  # --- Deploys ------------------------------------------------------------
  # comin polls this repo every 60 s and runs `switch` when main gets a new
  # commit, so merging a PR is enough to deploy it. It builds
  # nixosConfigurations.<networking.hostName>, i.e. `homelab`.
  # Pushing to a `testing-homelab` branch (on top of main) activates it with
  # `test` instead: live until the next reboot, without a boot menu entry.
  # Status: `comin status`; logs: `journalctl -u comin -f`.
  services.comin = {
    enable = true;
    remotes = [
      {
        name = "origin";
        url = "https://github.com/Wartijn/nixos.git";
        branches.main.name = "main";
      }
    ];
  };

  environment.systemPackages = with pkgs; [
    git
    vim
    htop
    pciutils
    usbutils
    libva-utils # `vainfo` to check that the iGPU works
  ];

  # Leave this at the release you first installed with, even after upgrading nixpkgs.
  system.stateVersion = "26.11";
}
