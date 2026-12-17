layerdesk turns a stock Linux install into a small, keyboard-driven desktop: XFCE with the i3 tiling window manager on top, a shell and CLI toolset, three matching colour themes, and Chromium. One command installs it; running it again updates it.

# What you need

**A base system.** The desktop is built and tested on **Void Linux**, **Arch Linux** and **Fedora** (x86_64). Every other distro gets the shell and tools layer (`core`) only.

| Base | Shell + tools (`core`) | Desktop |
|----|----|----|
| Void Linux (x86_64) | yes | **yes, tested** (the reference) |
| Arch Linux (x86_64) | yes | **yes, tested** |
| Fedora 45 (x86_64) | yes | **yes, tested** |
| Ubuntu, Xubuntu, Debian … | yes | not supported yet (`LAYERDESK_FORCE_DESKTOP=1` to try) |

Differences on Arch and Fedora: the workspaces in the panel are the stock XFCE pager (the i3 workspaces plugin is only packaged on Void), and the GTK theme Arc is built from its upstream release on Arch (it is not in the repos).

On the base you need:

- a normal user (not root) that can use `sudo` or `doas`, and a working network connection;
- `curl` and `tar`;
- a graphics-capable machine or VM. Tested with 2 cores, 4 GB RAM, 32 GB disk (about 8 GB used).

**Void base install, in short.** Boot the Void live ISO (the *base* one is enough), run `void-installer`, set up the network and a user in the `wheel` group, install to disk, reboot. Then install `sudo` (`xbps-install -S sudo`) and allow `wheel` with `visudo`. The [Void handbook](https://docs.voidlinux.org/installation/) covers the installer step by step.

# Install

``` bash
curl -fsSL https://github.com/alberto-quintero/layerdesk/releases/latest/download/install.sh | sh
```

It downloads a versioned tarball, checks its sha256, unpacks it into `~/.local/share/layerdesk` and runs the setup. Options go after `sh -s --`:

| Option | Effect |
|----|----|
| `--download` | download and verify only; run nothing (see below) |
| `--version <ver>` | install that release instead of the latest |
| `--only core` | only the shell and tools, no desktop |
| `--only desktop` | only the desktop |
| `--dry-run` | print what would be done, change nothing |
| `--no-backup` | skip the safety copy of your existing configs (see Going back) |
| `--uninstall` | undo the install and put your previous configs back |

**Read it before you run it.** Piping a script into `sh` means trusting it blindly, so you can fetch and inspect everything first:

``` bash
curl -fsSL https://github.com/alberto-quintero/layerdesk/releases/latest/download/install.sh | sh -s -- --download
# unpacked into ~/.local/share/layerdesk: read the scripts, then
~/.local/share/layerdesk/setup.sh --dry-run   # what it would do
~/.local/share/layerdesk/setup.sh             # do it
```

**Reboot after the first install** (the login screen needs it), then pick **Xfce Session** at the login screen.

# What you get

- **Desktop:** XFCE panel (apps button, workspaces, tray, volume, battery, clock) with i3 as the window manager, new windows tiled in a binary layout, rofi as launcher, a themed login and lock screen, PipeWire audio.
- **Themes:** `standard-dark` (default), `standard-light` and `tomorrow-blue`, each with its own wallpaper, panel, terminal and rofi colours. Pick one with `Super+Shift+t`; it is remembered.
- **Browser:** Chromium (Google Chrome on Ubuntu), set as the default, with no extensions or policies added: it does not say it is managed by an organization.
- **Web apps:** WhatsApp, YouTube, YouTube Music, Google Calendar and TickTick as borderless windows, from `Super+w`.
- **Apps:** Thunar with archive support (xarchiver), zathura as the PDF viewer, Ristretto for images, Mousepad, pavucontrol.
- **Shell and tools:** zsh and Emacs (as a daemon) come from your distro's packages. Neovim, fzf, starship, terraform, aws-cli and opencode are pinned to exact versions through [mise](https://mise.jdx.dev) (`~/.config/mise/config.toml`).
- **Fonts:** JetBrains Mono, Comic Mono, Comic Shanns, Nerd Font symbols.

# Keys

`Super` is the Windows key (Cmd on Apple keyboards).

| Key | Action |
|----|----|
| `Super+d` / `Super+space` | launcher |
| `Super+t` | terminal |
| `Super+b` | browser |
| `Super+w`, then a key | web app: `w` WhatsApp, `y` YouTube, `m` YouTube Music, `c` Calendar, `t` TickTick |
| `Super+f` | file manager (Thunar) |
| `Super+p` | screenshot, whole screen, saved to `~/Pictures` |
| `Super+Shift+p` | screenshot of a dragged region |
| `Super+l` | lock the screen |
| `Super+q` | close the window |
| `Super+Shift+f` | fullscreen |
| `Super+1` .. `9` | go to workspace (add `Shift` to move the window) |
| `Super+Shift+t` | theme picker |
| `Super+Shift+e` | log out |

# Make it yours

Nothing personal is overwritten on updates; put your own settings in these files:

| File                           | For                                |
|--------------------------------|------------------------------------|
| `~/.zshrc.local`               | shell                              |
| `~/.profile.local`             | environment                        |
| `~/.config/i3/config.d/*.conf` | key repeat, layouts, extra i3 keys |
| `~/.config/mise/conf.d/*.toml` | extra tools and versions           |

## Web apps: add, change or remove

The web apps (`Super+w`, then a key) are defaults you own, not part of the managed files. layerdesk
copied them into your home once; updates never overwrite or bring them back.

- **Remove one:** delete its launcher `~/.local/share/applications/layerdesk-<name>.desktop` and its
  `bindsym` line in `~/.config/i3/config.d/10-webapps.conf`.
- **Remove them all:** delete `~/.config/i3/config.d/10-webapps.conf` (and the launchers if you want them gone from rofi).
- **Add one:** copy a launcher to `~/.local/share/applications/layerdesk-<name>.desktop`, change `Name`, the
  `--app=` URL, `Icon` and `StartupWMClass` (the site's host name), then add a `bindsym` line in the
  `mode` block of `10-webapps.conf` and the key in the prompt text. Reload i3 with `Super+Shift+c`.

# Updating, and going back

**Updating:** run the install command again. It fetches the latest release and re-applies it. Dotfiles are symlinks into `~/.local/share/layerdesk`, so they follow the update.

**Before it changes anything**, the first install saves a tarball of your existing configs (`~/.config/xfce4`, `~/.config/i3`, shell files, and anything else it is about to replace) as `~/layerdesk-backup-<timestamp>.tar.gz`. Skip it with `--no-backup`. On top of that, every file the installer replaces is first moved next to the original as `<name>.layerdesk-bak.<timestamp>`.

**Uninstalling:**

``` bash
~/.local/share/layerdesk/setup.sh --uninstall --dry-run   # list what would be undone
~/.local/share/layerdesk/setup.sh --uninstall             # asks, then does it
```

Everything the installer did is recorded in `~/.local/state/layerdesk/manifest`. Uninstalling removes our links and copied files, puts your original files back, removes the files we added under `/etc` and `/usr/share`, and restores your login shell. It does *not* remove installed packages, enabled services (the display manager) or mise's downloaded tools: those may be used by other things, so remove them with your package manager if you want them gone. A backup is only put back where nothing else has taken its place since; otherwise it stays and you are told.
