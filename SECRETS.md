# Secrets (sops-nix)

Secrets are stored encrypted in `secrets/homelab.yaml`. You can decrypt them with
your personal age key, and the box can decrypt them with its SSH host key. At each
activation the box writes each secret to `/run/secrets/<name>`. Plaintext never
enters the Nix store or git.

sops-nix stays off until `secrets/homelab.yaml` exists. Until then, every rebuild
shows a warning that points here.

## One-time setup (on your laptop, in the repo)

```sh
nix develop   # gives you sops, age and ssh-to-age
```

1. **Create your personal key:**
   ```sh
   mkdir -p ~/.config/sops/age
   age-keygen -o ~/.config/sops/age/keys.txt
   ```
   It prints your public key (`age1...`). **Back up `keys.txt`** in your password
   manager. If you lose it, you can no longer edit your secrets.

2. **Get the box's public key** from its SSH host key:
   ```sh
   ssh-keyscan -t ed25519 homelab.local | ssh-to-age
   ```

3. **Put both public keys in `.sops.yaml`** in place of the `age1REPLACE_...` lines.

4. **Create the secrets file.** This opens your editor. Enter plain YAML, and it's
   encrypted when you save:
   ```sh
   mkdir -p secrets
   sops secrets/homelab.yaml
   ```
   ```yaml
   example: hello
   ```

5. **Commit both files and open a PR:**
   ```sh
   git add .sops.yaml secrets/homelab.yaml
   ```
   Flakes only see files that git tracks, so `git add` is required. Once the file
   exists, the build fails if it lacks a key named in `hosts/homelab/secrets.nix`.

6. **After merging**, comin deploys it to the box within a minute. Check on the box:
   ```sh
   sudo cat /run/secrets/example   # should print: hello
   ```

## Day to day

- **Edit or add secrets:** `sops secrets/homelab.yaml`, then declare each new key in
  `hosts/homelab/secrets.nix`.
- **Use a secret:** point a module's `*File` option at it, e.g.
  `passwordFile = config.sops.secrets.foo.path;`. Set `owner` to the service's user.
  `restartUnits` restarts the service when the secret changes.
- **Services that only read a config file:** use `sops.templates` (example in
  `hosts/homelab/secrets.nix`).
- **New machine or new admin key:** add it to `.sops.yaml`, then run
  `sops updatekeys secrets/homelab.yaml`.
- **Reinstalling the box** generates a new SSH host key, so repeat step 2 and run
  `updatekeys`. Alternatively, back up `/etc/ssh/ssh_host_ed25519_key` and restore it
  before the first boot.
