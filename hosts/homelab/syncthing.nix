# Syncthing: keeps the `notes` folder in sync between the laptop, the phone and this box.
# The box is always on, so the laptop and phone don't have to be online at the same time:
# each one syncs with the box whenever it can. Setup on the other devices: see README.md.
let
  # The laptop and phone, by their Syncthing device ID. On the laptop it's under
  # Actions > Show ID in the Syncthing GUI; on the phone it's shown in Synctrain.
  # Only devices listed here can connect: the box drops any device added in its GUI.
  devices = {
    # laptop.id = "XXXXXXX-XXXXXXX-XXXXXXX-XXXXXXX-XXXXXXX-XXXXXXX-XXXXXXX-XXXXXXX";
    # iphone.id = "XXXXXXX-XXXXXXX-XXXXXXX-XXXXXXX-XXXXXXX-XXXXXXX-XXXXXXX-XXXXXXX";
  };
in
{
  services.syncthing = {
    enable = true;
    # Runs as the `syncthing` user, with its config and folders in /var/lib/syncthing.

    # TCP/UDP 22000 for syncing and UDP 21027 for finding devices on the LAN.
    # Away from home, devices reach the box through Tailscale or Syncthing's relays
    # (traffic is end-to-end encrypted either way).
    openDefaultPorts = true;

    # The web GUI stays on 127.0.0.1:8384 (the default). Everything is set here, so you
    # rarely need it; reach it through SSH when you do (see README.md).

    settings = {
      options.urAccepted = -1; # don't ask about anonymous usage reporting

      inherit devices;

      folders.notes = {
        path = "/var/lib/syncthing/notes";
        # Shared with every device above.
        devices = builtins.attrNames devices;

        # Keep old versions of changed and deleted notes for a year, in
        # /var/lib/syncthing/notes/.stversions, so a bad edit or delete can be undone.
        versioning = {
          type = "staggered";
          params.maxAge = toString (365 * 24 * 60 * 60);
        };

        # Files the box doesn't sync, so they don't travel between the laptop and the
        # phone either. (?d) lets Syncthing delete them when it removes their folder.
        ignorePatterns = [
          "// Obsidian's open tabs and panes: different on each device"
          "(?d)/.obsidian/workspace*.json"
          "// Editor swap, backup and lock files (Vim, Emacs, gedit, ...)"
          "(?d)*.swp"
          "(?d)*.swo"
          "(?d)*~"
          "(?d).#*"
          "(?d).DS_Store"
        ];
      };
    };
  };
}
