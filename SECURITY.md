# Security

layerdesk is an installer: it runs on your machine with your user's privileges and uses `sudo`
or `doas` to install packages, write a few files under `/etc` and `/usr`, and enable a display
manager. Treat changes to it accordingly.

## Reporting a vulnerability

Please **do not open a public issue**. Use GitHub's private reporting:
<https://github.com/alberto-quintero/layerdesk/security/advisories/new>

This is a hobby project maintained by one person. I read reports as soon as I can and will fix real
problems, but there is no response-time guarantee.

## What is in scope

- The scripts in this repository (`install.sh`, `setup.sh`, `lib/`, `layers/`, `os/`, the dotfile
  scripts) doing something dangerous: running downloaded content unverified, writing outside what
  the manifest records, wrong file permissions, command injection through environment or file names.
- The release process: a way to get a file onto a release that CI did not build.

Out of scope: vulnerabilities in the packages your distro installs (report them upstream), and a
user who edits the scripts and then runs them.

## Supported versions

Only the latest release. Updating is re-running the install command.

## Verifying a release

Every release file is built by GitHub Actions from the tagged commit. Besides the `.sha256` that
`install.sh` checks, each release carries a build-provenance attestation. To check a download
yourself (needs the [GitHub CLI](https://cli.github.com)):

```sh
gh attestation verify layerdesk-<version>.tar.gz --repo alberto-quintero/layerdesk
```

To read everything before running anything, use `install.sh --download` (see the
[README](README.md)): it unpacks the verified release and stops.
