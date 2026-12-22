# Contributing

dclean deletes files, so changes are reviewed for safety first.

1. Every delete goes through `safe_rm`; every external command through `run_live` or `run_ext`. Do not add another `rm`.
2. A new target needs: an allow-list entry in `path_ok`, a `RISK` level and warning in `info`, a dry-run path, and tests in `tests/run.sh`.
3. Targets that can hold user data (not regenerable) are MED or HIGH and never part of `all`.
4. Keep it bash 3.2 compatible (macOS `/bin/bash`): no `mapfile`, `declare -A`, `${v,,}`.
5. Run `make lint test` before opening a PR. Tests run in a sandbox and never touch your home.
6. Never paste real paths, tokens or screenshots of your home folder in issues.

Security bugs: see SECURITY.md, do not open a public issue.
