# ovpm

A small wrapper around OpenVPN client systemd units (`openvpn-client@<name>.service`),
plus a directory-drop convention for installing `.ovpn` configs and managing their
credentials, so you never have to go poking around in `/etc/openvpn/client` by hand.

## Requirements

- `systemd` with `openvpn-client@.service` templated unit configured
- Configs live at `/etc/openvpn/client/<name>.ovpn`, with a `<name>.conf` symlink
  pointing at it (this is what the systemd unit actually reads)

## Installing

No package yet — for now, install directly from this repo:

```sh
git clone /path/to/ovpm ~/ovpm   # or wherever you keep it
sudo ln -sf ~/ovpm/ovpm /usr/local/bin/ovpm
```

That's it — `ovpm` is a single self-contained `bash` script with no build step.
Requires `openvpn` and `systemd` (see [Requirements](#requirements) above).

To update later, `git pull` inside the repo — the symlink always points at the
current checkout, so there's nothing else to reinstall.

To remove: delete the symlink (`sudo rm /usr/local/bin/ovpm`) and, if you installed
any completions, the files listed in [Shell completion](#shell-completion) below.

## Commands

```
ovpm start [name]              Start a VPN, auto-syncing profiles/ first
                                when run as root (prompts if name omitted)
ovpm stop                      Stop all running VPNs
ovpm restart [name]            Stop then start a VPN (also auto-syncs)
ovpm status                    Show systemd status for all VPN units
ovpm list                      List configured VPNs

ovpm sync [--dry-run]          Install *.ovpn from profiles/ into
                                /etc/openvpn/client, wiring up secrets

ovpm edit [name]                Open a VPN's real .ovpn file in $EDITOR
ovpm remove [name]               Delete a VPN's .ovpn + .conf

ovpm secret set <name> <file>   Stage a per-config secret for one VPN
ovpm secret set-all <file>      Stage a shared secret used by all VPNs
ovpm secret unset <name>        Remove a per-config secret override
ovpm secret status              Show which secret each VPN would use

ovpm completion {bash|zsh|fish} Print a shell completion script
```

`sync` / `edit` / `remove` need root (`sudo ovpm ...`) — they write directly to
root-owned files under `/etc/openvpn/client`. `start` / `stop` / `restart` / `status`
don't gate on root themselves; they just call `systemctl`, so whether you need `sudo`
depends on your own system's systemd/polkit policy for managing units — the same as
running `systemctl start openvpn-client@name` directly. `list` and `secret *` only
touch your own profiles/secrets directory and never need root.

Since new profiles/secrets only get auto-installed by `start` when it's run as root
(installed files are root-owned `600`, unreadable otherwise), if `start` doesn't need
`sudo` on your system, run `sudo ovpm sync` once after dropping in something new —
after that, plain `ovpm start` picks it up.

### Why `start`/`stop`/`restart`/`status` might not need `sudo` at all

On many desktop Linux setups (this one included), a regular user can already run
`systemctl start/stop` on *system* units like `openvpn-client@name.service` without
`sudo`. That's not something `ovpm` grants — it's entirely up to `systemd`/`polkit`,
the same as if you ran `systemctl start openvpn-client@name` yourself. Concretely, two
things need to line up:

1. Your user is in the **`wheel`** group (check with `groups $USER`).
2. Polkit's default rules (`/usr/share/polkit-1/rules.d/50-default.rules`) declare
   `wheel` an admin identity for *any* action requiring admin authentication —
   including `org.freedesktop.systemd1.manage-units`, the action that gates
   `systemctl start`/`stop` on system services.

In practice this means the *first* admin-requiring action in a login session may
prompt you for **your own password** (not root's) via a polkit agent, and — because
that policy is `auth_admin_keep` for active sessions — polkit remembers you're
authenticated for the rest of that session, so it can end up feeling like it never
asks at all if something else already triggered that prompt earlier in the session.

If you're **not** in `wheel` (or your distro's polkit rules differ), `start`/`stop`/
`restart` will most likely fail with something like `Interactive authentication
required` — in that case just run them with `sudo` too.

## Adding configs: directory-drop + `sync`

Instead of hand-copying files into `/etc/openvpn/client` and wiring up symlinks
yourself, drop a raw `.ovpn` file into your profiles directory:

```
cp somewhere/newsite.ovpn ~/.config/ovpm/profiles/newsite.ovpn
sudo ovpm start newsite
```

**`start`/`restart` auto-sync first** — dropping a file in and starting it is enough,
no separate `sync` step required. Auto-sync stays quiet when there's nothing new, so
it never adds noise to a normal `start`. Run `sudo ovpm sync` directly any time you
want to install everything staged without starting anything (e.g. right after staging
a secret).

`sync` will, for every `*.ovpn` in the profiles dir:

- install it to `/etc/openvpn/client/<name>.ovpn` (mode `600`, `root:root`)
- create/refresh the `/etc/openvpn/client/<name>.conf` symlink
- resolve and wire up a secret if one is staged for it (see below)

Profiles directory defaults to `~/.config/ovpm/profiles/`. Override with the
`OVPM_CONFIG_DIR` environment variable (profiles live at `$OVPM_CONFIG_DIR/profiles`).
Note: this resolves against the real invoking user's home even when you run `sudo ovpm
sync` (via `$SUDO_USER`), so staged files always come from your own account, not root's.

Use `sync --dry-run` to preview what would happen without touching anything.

## Secrets: per-config or shared

Some setups want every config to share one login, others want per-site credentials.
`ovpm` supports both, resolved in this order at `sync` time:

1. `~/.config/ovpm/secrets/<name>.auth` — a secret dedicated to one config
2. `~/.config/ovpm/secrets/shared.auth` — the default used by any config with no
   override of its own
3. Neither staged — the config's existing `auth-user-pass` line (if any) is left
   completely untouched

```
# One shared login for everything
ovpm secret set-all ~/creds/shared-login.txt
sudo ovpm sync

# Override just one config
ovpm secret set office-vpn ~/creds/office-login.txt
sudo ovpm sync

# Go back to the shared login for that config
ovpm secret unset office-vpn
sudo ovpm sync
```

Each secret file is the standard OpenVPN `auth-user-pass` format — two lines,
username then password. See `shared.auth.example` in this repo. `sync` installs
whatever secret it resolves at `600`, `root:root`, and rewrites the *single*
`auth-user-pass <path>` line inside the installed `.ovpn` to point at it. Configs
using certificate-only auth (no `auth-user-pass` line at all) are never touched.

**`sync` only ever manages files it installed itself.** It never reads, moves, or
copies anything you haven't explicitly staged via `secret set`/`set-all`.

## Shell completion

`ovpm` can print its own completion script for bash, zsh, or fish (`ovpm completion
{bash|zsh|fish}`). The easiest way to install it for whichever shells you have:

```sh
scripts/install-completions.sh          # installs for every shell found on $PATH
scripts/install-completions.sh fish     # or just specific ones
```

- **fish** → `~/.config/fish/completions/ovpm.fish` (user-level, auto-loaded, no sudo)
- **bash** → `~/.local/share/bash-completion/completions/ovpm` (needs the
  `bash-completion` package installed to auto-load; otherwise `source` it from
  `~/.bashrc` manually — the script tells you the exact line if it's missing)
- **zsh** → `/usr/local/share/zsh/site-functions/_ovpm` (system-wide, needs `sudo`,
  but it's already on `$fpath` by default so no `.zshrc` changes needed)

Re-run any time (e.g. after pulling an update) — it's safe to overwrite.

Completes subcommands, and for `start`/`edit`/`remove`/`secret set`/`secret unset`,
completes VPN names pulled live from `ovpm list`.

## Testing

```sh
tests/run.sh              # run everything
tests/run.sh privilege    # only cases matching *privilege*
```

Every test runs in its own throwaway sandbox under `/tmp` — fake `VPN_DIR`, fake
`OVPM_CONFIG_DIR`, a mocked `systemctl` — and never touches the real
`/etc/openvpn/client` or your real `~/.config/ovpm`.

## Optional: DNS handling via `systemd-resolved`

If your OpenVPN server pushes DNS settings, and you want them applied through
`systemd-resolved` instead of clobbering `/etc/resolv.conf` directly, add hooks like
this inside the `.ovpn` file itself (before dropping it into the profiles dir):

```
script-security 2
up /usr/bin/update-systemd-resolved
down /usr/bin/update-systemd-resolved

dhcp-option DOMAIN-ROUTE .
dhcp-option DNS 192.168.200.170
```

`update-systemd-resolved` ships with the `openvpn-update-systemd-resolved` package on
most distros. This is entirely optional and has nothing to do with `ovpm` itself — it's
just documented here since it's a common pairing with these configs.

## Security notes

- `.ovpn` files here typically embed a CA cert, client cert, and **client private
  key**. Secret files contain plaintext credentials. None of this belongs in git —
  `.gitignore` in this repo excludes `*.ovpn`, `*.auth`, `credits*`, `shared.auth*`,
  `profiles/`, and `secrets/` for exactly this reason. A pre-commit hook also blocks
  any staged content that looks like a private key or certificate, as a backstop.
- `sync` always installs configs and secrets at `600`, `root:root` — tighter than the
  `644` you'll get if you `cp` things into place by hand.

## License

MIT — see [LICENSE](LICENSE).
