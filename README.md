# layerdesk

<p align="center"><img src="docs/img/layerdesk-banner.png" alt="layerdesk: XFCE + i3, one command" width="640"></p>

A small, keyboard-driven Linux desktop laid over a stock install: XFCE with the i3 tiling window
manager, zsh + starship, Emacs as a daemon, a pinned set of dev tools (terraform, aws-cli, neovim,
fzf, opencode), Chromium with Bitwarden, three matching colour themes. One command installs it,
running it again updates it, `--uninstall` puts your previous configs back.

It is opinionated and personal (the defaults are the author's taste, web apps included), and
everything is meant to be edited or deleted. See [docs/getting-started.md](docs/getting-started.md)
for the full walkthrough.

## Install

```sh
curl -fsSL https://github.com/alberto-quintero/layerdesk/releases/latest/download/install.sh | sh                    # everything
curl -fsSL https://github.com/alberto-quintero/layerdesk/releases/latest/download/install.sh | sh -s -- --only core  # shell/tools only
```

Prefer to read it first? `... | sh -s -- --download` unpacks the release into
`~/.local/share/layerdesk` and stops. From a checkout: `./setup.sh [--only core|desktop] [--dry-run] [--no-backup]`,
and `./setup.sh --uninstall` to undo it. Run it as your normal user (it uses sudo/doas).
Re-running is safe; anything it replaces is moved aside as `*.layerdesk-bak.<timestamp>`, and the
first install also saves a tarball of your existing configs.

| OS                | core      | desktop                               |
|-------------------|-----------|---------------------------------------|
| Void (glibc)      | supported | supported (reference, tested)         |
| Arch, Fedora      | supported | supported (tested)                    |
| Ubuntu and others | supported | skipped (`LAYERDESK_FORCE_DESKTOP=1`) |
| FreeBSD           | later     | later                                 |
| macOS             | later     | n/a                                   |

No Linux installed yet? There is an installer ISO for Void Linux. It is an **installer**, not a finished
desktop: you boot it and install Void on a disk (a computer or a VM), and at the first boot the machine
downloads and installs the desktop and its packages by itself (about 5 to 10 minutes, with a progress screen),
then reboots into a working desktop where you log in with the user you chose. Details, verification and
options: [docs/images.md](docs/images.md). If you do not want an installer, use the script above on the
system you already have.

## Making it yours

Nothing personal is overwritten on updates. Your own settings go in the hooks:
`~/.zshrc.local`, `~/.profile.local`, `~/.config/mise/conf.d/`, `~/.config/i3/config.d/`.

The web apps (WhatsApp, YouTube, ...) are *seeded defaults*: copied once into your home, then yours.
Edit or delete `~/.config/i3/config.d/10-webapps.conf` and the `~/.local/share/applications/layerdesk-*.desktop`
launchers; updates never bring them back or overwrite your changes.

## Repository layout

| Path | What |
|---|---|
| `install.sh` | curl-pipe bootstrap: downloads a release, checks its sha256, runs `setup.sh` |
| `setup.sh` | engine: detect the OS, back up, run the layers; also `--uninstall` |
| `lib/common.sh`, `lib/uninstall.sh` | helpers (`link_file`, `copy_file`, `seed_file`, ...), the manifest and the undo |
| `os/<os>.sh` | package lists and per-OS hooks (update, install, services, login shell) |
| `layers/core.sh` | zsh, fonts, mise and the tools it pins |
| `layers/desktop.sh` | XFCE + i3, rofi, picom, xfconf, display manager |
| `dotfiles/<layer>/` | mirrors `$HOME`; symlinked, so they follow updates |
| `seed/<layer>/` | mirrors `$HOME`; copied once, then the user's |
| `xfce/xfconf/` | xfconf XML, copied (xfconfd replaces symlinks) |
| `fonts/`, `wallpapers/` | bundled fonts (own licenses, see [THIRD-PARTY.md](THIRD-PARTY.md)); generated wallpapers |
| `test/` | `install-test.sh` and `uninstall-test.sh` (the second needs root: run it in a container) |
| `tools/` | `check.sh` (every gate, also run by CI), `release-build.sh` (what the release workflow runs) |
| `images/` | `layerdesk-install` and `layerdesk-firstboot`: the installer on the ISO and the script that installs the desktop at the first boot (not part of the release tarball) |
| `.github/` | CI, release workflow, issue and PR templates, CODEOWNERS |

## Tool versions (mise)

Dev CLIs come from [mise](https://mise.jdx.dev), pinned in `dotfiles/core/.config/mise/config.toml`.
That file is symlinked, so changing a version is a change to this repo; your own tools go in
`~/.config/mise/conf.d/*.toml`.

```sh
mise ls --outdated            # what is behind
mise use -g terraform@1.18.0  # pin one (edits the repo file)
mise up --bump                # bump all to latest (edits the repo file)
```

## Keeping XFCE changes made in the GUI

xfconf files are copied, not linked. After tweaking in the settings GUI, copy
`~/.config/xfce4/xfconf/xfce-perchannel-xml/<channel>.xml` back into `xfce/xfconf/` (only the
channels this repo manages).

## Verifying a download

Each release is built by GitHub Actions from its tag and carries a build-provenance attestation:

```sh
gh attestation verify layerdesk-<version>.tar.gz --repo alberto-quintero/layerdesk
```

`SHA256SUMS` is the list of hashes the attestation was built from, so it is not itself an attested file: check
it with `sha256sum -c SHA256SUMS`.

`install.sh` itself checks the tarball against its `.sha256`. See [SECURITY.md](SECURITY.md).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md): `tools/check.sh` is the gate for a pull request. Releases are
described in [docs/releasing.md](docs/releasing.md).

## Disclaimer

**How this is made.** This repository is built with heavy use of AI. The decisions and the design are
mine (what it does, what it leaves alone, how it undoes itself); the execution, meaning the code, the tests,
the CI and the docs, is written entirely by an AI assistant under my direction. I review the
results and test installs in virtual machines, but read the scripts before you run them, as you should with
any installer. Pull requests are welcome, and AI-assisted ones are fine; you are responsible for what you submit.

**No warranty.** It changes files in your home directory and installs system packages and services with
`sudo`. It is provided as is, without warranty of any kind (see [LICENSE](LICENSE)). It backs up what it
replaces and `setup.sh --uninstall` reverses it, but keep your own backups.

**Not affiliated.** This is an independent personal project, not affiliated with or endorsed by Void Linux,
Arch Linux, Fedora, Ubuntu, XFCE, i3 or any other project it configures or installs. Packages come from your
distribution's own repositories.

## License

MIT, see [LICENSE](LICENSE). Bundled fonts keep their own licenses: [THIRD-PARTY.md](THIRD-PARTY.md).
