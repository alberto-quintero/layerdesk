# Contributing

layerdesk is a personal desktop made public. The defaults are the author's taste, so the best
contributions are the ones that make it **work on more machines** or **break less**: a distro port,
a bug fix, a clearer doc, a test. For a change in taste (another default theme, another launcher),
open an issue first so you do not spend time on something that will not be merged. Anything is fine
as a fork.

## Before you open a pull request

```sh
tools/check.sh
```

That is exactly what CI runs: required files, a scan for secrets and personal leftovers, `sh -n`,
`shellcheck -x`, `xmllint`, validation of the i3 config (when `i3` and `xvfb-run` are installed),
the installer test, and the install/uninstall test in an Ubuntu container (needs Docker; pass
`--no-docker` to skip the Docker steps while you iterate).

If you touched a layer or an `os/` file, say in the PR which distro you installed it on. VMs are
fine. `setup.sh --dry-run` shows what a change would do without doing it.

## How the code is organised

See the layout table in the [README](README.md). The rules that matter:

- **POSIX `sh`** in `setup.sh`, `install.sh`, `lib/`, `layers/`, `os/` and the scripts in
  `dotfiles/*/.local/bin`. No bashisms. `set -eu` is on.
- **`[ cond ] && cmd` as the last command of a loop body, function or script silently aborts under
  `set -e` when the condition is false.** Use `if ...; then ...; fi` and end functions that loop with
  `return 0`. This has already bitten this project twice.
- **Everything the installer changes outside the repo must be undoable.** Use the helpers in
  `lib/common.sh` (`link_file`, `copy_file`, `seed_file`, `write_root_file`, `root_link`, ...): they back up
  what they replace and record it in the manifest, and `--uninstall` replays it. If you add a new kind
  of change, teach `lib/uninstall.sh` to undo it and add a case to `test/uninstall-test.sh`.
- **User-owned defaults** (things people are expected to edit or delete, like the web apps) go in
  `seed/`, not `dotfiles/`: seeded files are copied once and never overwritten.
- **Packages and services are never removed** by `--uninstall`.
- Pin versions (mise, release tarballs, checksums) instead of following "latest".

## Adding a distro

Copy the closest `os/<distro>.sh`, set the package lists and the hooks it defines, and add the OS id
to `LAYERDESK_DESKTOP_OSES` in `layers/desktop.sh` once the desktop works end to end. A port is done
when a fresh VM goes through `setup.sh`, the desktop starts after a reboot, and `setup.sh --uninstall`
leaves nothing of ours behind (apart from packages and services). Say which VM image you used.

## Commits and reviews

Small, focused commits with a one-line subject. Every pull request is reviewed by the maintainer
(`CODEOWNERS`); anything that runs on a user's machine, `sudo` included, gets read line by line, so
keep changes easy to read. `main` is protected and releases are only ever cut by the maintainer
(see [docs/releasing.md](docs/releasing.md)).

By contributing you agree your work is released under the [MIT license](LICENSE).
