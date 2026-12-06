# Encrypted secrets with sops-nix. Setup and day-to-day use: see SECRETS.md.
{ config, lib, ... }:
let
  # All of this host's secrets live in one encrypted file.
  secretsFile = ../../secrets/homelab.yaml;
  hasSecrets = builtins.pathExists secretsFile;
in
{
  # Until secrets/homelab.yaml exists, sops-nix stays off so the system still builds.
  warnings = lib.optional (
    !hasSecrets
  ) "sops-nix is off: secrets/homelab.yaml doesn't exist yet. See SECRETS.md.";

  sops = lib.mkIf hasSecrets {
    defaultSopsFile = secretsFile;

    # Decrypt with the box's own SSH host key, so there's no extra key to copy onto it.
    age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];

    # Each entry becomes a file at /run/secrets/<name>, readable by root only unless you
    # set owner/group/mode. Every name here must exist as a key in secrets/homelab.yaml,
    # or the build fails.
    secrets = {
      example = { };

      # A secret for a service:
      # forgejo-mail-password = {
      #   owner = config.users.users.forgejo.name;
      #   restartUnits = [ "forgejo.service" ];
      # };

      # A login password (put a `mkpasswd -m yescrypt` hash in the file):
      # user-password.neededForUsers = true;
      # ...then: users.users.martijn.hashedPasswordFile = config.sops.secrets.user-password.path;
    };

    # For services that only read a config file and won't take a path to a secret, use a
    # template. sops-nix fills in the placeholders on the box. The rendered file is at
    # config.sops.templates."<name>".path
    # templates."app.env".content = ''
    #   API_TOKEN=${config.sops.placeholder.example}
    # '';
  };
}
