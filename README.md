# dclean

[![ci](https://github.com/thevinodpatidar/dclean/actions/workflows/ci.yml/badge.svg)](https://github.com/thevinodpatidar/dclean/actions/workflows/ci.yml) [![license: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE) ![platform: macOS](https://img.shields.io/badge/platform-macOS-lightgrey)

Find what is eating your Mac's disk and clear the safe parts, with a preview and a confirmation for everything.

**dclean removes files.** Restorable targets go to the Trash by default, regenerable ones and `--delete` are permanent. Always start with a dry run (`-n`).

```
dclean                   # interactive menu (arrows, space, enter)
dclean scan              # sizes of every target
dclean scan caches       # biggest items of one target, with age
dclean clean -n all      # dry run: lists what WOULD go, deletes nothing
dclean clean caches      # real clean, asks first
dclean worktrees         # git worktrees with SAFE / REVIEW / KEEP verdicts
```

## Install

Releases are built by GitHub Actions with a provenance attestation (`gh attestation verify <file> --repo thevinodpatidar/dclean`). Read the script first (about 1000 lines of bash). It makes no network calls.

```
# download, verify, install
curl -fsSLO https://github.com/thevinodpatidar/dclean/releases/download/v1.1.0/dclean-1.1.0.tar.gz
curl -fsSLO https://github.com/thevinodpatidar/dclean/releases/download/v1.1.0/dclean-1.1.0.tar.gz.sha256
shasum -a 256 -c dclean-1.1.0.tar.gz.sha256
tar xzf dclean-1.1.0.tar.gz && install -m 755 dclean-1.1.0/dclean /usr/local/bin/dclean
```

Requires macOS and the stock `/bin/bash` 3.2. Docker, pnpm (via corepack) and Xcode are only needed for their targets.

## Targets and risk

| Risk | Target | Removes |
|---|---|---|
| LOW | turbo, npm, pnpm, xcode, sims, devcaches, logs | Regenerable caches, build output, unused simulators |
| MED | modules, caches, shots, installers, trash, worktrees | `node_modules`, app caches, screenshots, `.dmg`/`.pkg`, Trash, git worktrees. Each asks first |
| HIGH | docker | `docker system prune -af --volumes`. **Unused volumes (local databases) are lost.** Needs you to type `yes` |

`dclean clean all` only runs LOW targets.

## Safety design

- **Trash by default.** Caches, screenshots and installers move to `~/.Trash` (restorable from Finder). Regenerable targets (build caches, `node_modules`, logs) are removed for good, since trashing them frees no space. `--delete` (menu key `t`) removes everything permanently; `--trash` trashes every target.
- **Dry run** (`-n`, `--dry-run`, menu key `x`): runs the whole flow, lists every item, deletes and executes nothing. Enforced inside the only delete and exec functions.
- **One delete function.** Every path is resolved to its real location and must sit inside the folders its target owns. Home, `~/Documents`, `~/Desktop`, `~/.ssh`, `~/.gnupg`, Keychains and similar are protected. Symlinks are never followed out.
- **Sensitive data is kept:** `.env*`, private keys, `*.pem`, cookies, `Login Data`, `.netrc`, `*.kdbx`, `*.tfstate` and similar are never deleted by user-data targets. A worktree holding an ignored `.env` is marked KEEP. Matching is by file name only.
- **Worktrees** are removed only after a checklist. Uncommitted or unpushed work, or a running process in them, makes them KEEP or locked.
- Refuses to run as root. Fixed system `PATH`, scrubbed environment, home folder read from the user database. Hostile repos cannot run hooks or `fsmonitor` through it. Docker is pruned only on a local socket.

See [SECURITY.md](SECURITY.md) for the threat model and limits.

## Shell integration

```
dclean completion zsh  > "${fpath[1]}/_dclean"     # zsh
dclean completion bash > /usr/local/etc/bash_completion.d/dclean
make install                                        # binary + man page into ~/.local (PREFIX=...)
```
Output honours `NO_COLOR` and `--no-color`. Exit codes: 0 ok, 1 a step failed or was refused, 2 bad usage, 130 interrupted.

## Project folders

`turbo`, `modules` and `worktrees` scan project folders. Choose them with `--root DIR` (repeatable) or `~/.config/dclean/roots` (one absolute path per line, owned by you, not group or world writable). Default: whichever of `~/Desktop ~/Developer ~/Projects ~/code ~/src ~/dev ~/work ~/repos` exist.

## Contributing and support

See [CONTRIBUTING.md](CONTRIBUTING.md), [SUPPORT.md](SUPPORT.md), [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) and [SECURITY.md](SECURITY.md).

## Uninstall

```
rm /usr/local/bin/dclean              # or wherever you installed it
rm -rf ~/.config/dclean               # optional: your roots file
```

## Tests

`tests/run.sh` runs 60 checks in a throwaway sandbox (path escapes, symlinks, sensitive files, dry run, hostile git config). It touches none of your files.
