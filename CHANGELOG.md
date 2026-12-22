# Changelog

## 1.2.0
- `NO_COLOR`, `TERM=dumb` and `--no-color` support; documented exit codes.
- `dclean completion zsh|bash`, a man page, and `make install` that installs it.
- Test fixtures use a neutral placeholder; `.gitguardian.yaml` ignores `tests/**`.
- shellcheck clean, fixed a menu row format bug.

## 1.1.0
- Trash by default for caches, screenshots and installers; `--delete` and menu key `t` for permanent delete; `--trash` trashes every target.
- Menu: no more duplicated rows on redraw, progress bar for the highlighted row, key-chip footer with TRASH / PERMANENT / DRY RUN badges.
- Safety: refuses to delete entries in a folder that others can write to (narrows the swap race); empty, `~` and trailing-slash paths covered by tests.
- Release: Homebrew removed for now; CI, build provenance attestation and sha256.

## 1.0.0
- Interactive menu with arrow keys, per-target scan, worktree checklist, result panel.
- Dry run mode for every command and target (`-n`, `--dry-run`, menu `x`), enforced at the delete and exec chokepoints.
- Hardened core: single `safe_rm`, protected folders, symlink-safe allow-lists, sensitive-file guard, git and Docker guards, no root, scrubbed environment, `/bin/bash` pinned.
- Configurable project folders (`--root`, `~/.config/dclean/roots`); no hardcoded paths.
- 38 sandboxed security and dry-run tests.
