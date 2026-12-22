#!/usr/bin/env bash
# shellcheck disable=SC1090,SC2034  # the sandbox sources the script under test and sets its variables
# Security regression tests. Everything runs in a throwaway HOME-like tree; real files are never touched.
set -u
D=$(cd "$(dirname "$0")/.." && pwd); BIN=$D/dclean
pass=0; failn=0
t() { if [ "$2" = "$3" ]; then pass=$((pass+1)); printf 'ok   %s\n' "$1"; else failn=$((failn+1)); printf 'FAIL %s (got %s, want %s)\n' "$1" "$2" "$3"; fi; }

# load the functions only (everything before the CLI parser), with H pointing at a sandbox
PLACEHOLDER="dclean-test-fixture-not-a-credential"
SB=$(mktemp -d); SB=$(cd -P "$SB" && pwd -P)
mkdir -p "$SB/home/Library/Caches/App" "$SB/home/Library/Logs" "$SB/home/Desktop/proj/node_modules/x" "$SB/home/.ssh" "$SB/home/Downloads" "$SB/outside"
echo "$PLACEHOLDER" > "$SB/home/.ssh/id_ed25519"; echo keep > "$SB/outside/precious"
LIB=$SB/lib.sh
sed -e '/^CLI_ROOTS=()/,$d' -e '/^\[ "\$(id -u)" -eq 0 \]/d' -e '/^H=\$(dscl/,/^\[ "\$H" = /d' "$BIN" > "$LIB"
run() { ( H="$SB/home"; HOME=$H; export HOME; source "$LIB" >/dev/null 2>&1; TRASHMODE=0; HP=$H; PROT=("$HP" "$HP/.ssh" "$HP/Library" "$HP/Desktop" "$HP/Downloads"); ROOTS=("$HP/Desktop"); "$@" ); }

# 1 deleting a protected dir or something outside the target's folder must fail
run safe_rm caches "$SB/home/.ssh"            >/dev/null 2>&1; t "refuses ~/.ssh as caches"        $? 1
run safe_rm caches "$SB/home/Library/Caches"  >/dev/null 2>&1; t "refuses the Caches root itself"  $? 1
run safe_rm caches "$SB/outside/precious"     >/dev/null 2>&1; t "refuses path outside Caches"     $? 1
run safe_rm caches "/"                        >/dev/null 2>&1; t "refuses /"                       $? 1
run safe_rm caches "relative/path"            >/dev/null 2>&1; t "refuses relative path"           $? 1
run safe_rm caches "$SB/home/Library/Caches/../../.ssh" >/dev/null 2>&1; t "refuses .. traversal" $? 1
# 1b empty or unset variable and tilde must never reach rm (Steam-style bug, unescaped ~)
run safe_rm caches ""            >/dev/null 2>&1; t "refuses empty path" $? 1
run safe_rm caches "~"           >/dev/null 2>&1; t "refuses literal ~" $? 1
run safe_rm caches "$SB/home"    >/dev/null 2>&1; t "refuses home itself" $? 1
run safe_rm caches "$SB/home/"   >/dev/null 2>&1; t "refuses home with trailing slash" $? 1
run safe_rm caches "$SB/home/Library/Caches/" >/dev/null 2>&1; t "refuses Caches root with trailing slash" $? 1
run safe_rm "" "$SB/home/Library/Caches/App" >/dev/null 2>&1; t "refuses empty target name" $? 1
# 2 symlink inside a cache dir pointing outside: link is removed, target survives
ln -s "$SB/outside" "$SB/home/Library/Caches/App/evil"
run safe_rm caches "$SB/home/Library/Caches/App/evil" >/dev/null 2>&1
t "symlink removed" "$([ -e "$SB/home/Library/Caches/App/evil" ] || [ -L "$SB/home/Library/Caches/App/evil" ] && echo present || echo gone)" gone
t "symlink target survives" "$([ -f "$SB/outside/precious" ] && echo yes || echo no)" yes
# 2b parent directory swapped for a symlink to outside: phys() resolves it and the allow-list rejects it
ln -s "$SB/outside" "$SB/home/Library/Caches/swap"
run safe_rm caches "$SB/home/Library/Caches/swap/precious" >/dev/null 2>&1
t "symlinked parent cannot reach outside" "$([ -f "$SB/outside/precious" ] && echo yes || echo no)" yes
# 2c parent writable by others: refused (swap-race hardening)
mkdir -p "$SB/home/Library/Logs/open/x"; chmod 777 "$SB/home/Library/Logs/open"
run safe_rm logs "$SB/home/Library/Logs/open/x" >/dev/null 2>&1; t "refuses entry in group/world-writable parent" $? 1
chmod 700 "$SB/home/Library/Logs/open"
# 3 allowed delete works
mkdir -p "$SB/home/Library/Logs/old"; run safe_rm logs "$SB/home/Library/Logs/old" >/dev/null 2>&1; t "allowed delete works" $? 0
# 3b trash mode: item moves to ~/.Trash, is restorable, nothing is lost
mkdir -p "$SB/home/.Trash" "$SB/home/Library/Caches/Moveme"; echo data > "$SB/home/Library/Caches/Moveme/f"
tm() { TRASHMODE=1; safe_rm caches "$SB/home/Library/Caches/Moveme"; }
run tm >/dev/null 2>&1; t "trash mode moves out of Caches" "$([ -e "$SB/home/Library/Caches/Moveme" ] && echo there || echo gone)" gone
t "trash mode keeps data in Trash" "$(cat "$SB/home/.Trash/Moveme/f" 2>/dev/null)" data
mkdir -p "$SB/home/Library/Caches/Moveme"; echo two > "$SB/home/Library/Caches/Moveme/f"; run tm >/dev/null 2>&1
nm=0; for f in "$SB/home/.Trash"/Moveme*; do [ -e "$f" ] && nm=$((nm+1)); done
t "trash mode never overwrites same name" "$nm" 2
tm_bad() { TRASHMODE=1; safe_rm caches "$SB/home/.ssh" >/dev/null 2>&1; echo $?; }
t "trash mode still refuses forbidden paths" "$(run tm_bad)" 1
mkdir -p "$SB/home/Library/Caches/Other"; tm_dry() { TRASHMODE=1; DRYRUN=1; safe_rm caches "$SB/home/Library/Caches/Other"; }
run tm_dry >/dev/null 2>&1; t "trash + dry run moves nothing" "$([ -d "$SB/home/Library/Caches/Other" ] && echo kept || echo moved)" kept
# default mode: caches trash, regenerable targets delete
dm() { TRASHMODE=1; use_trash caches && echo T; use_trash modules || echo D; use_trash logs || echo D; use_trash trash || echo D; }
t "default: caches trashed, modules/logs/trash permanent" "$(run dm | tr -d '\n')" TDDD
dd() { TRASHMODE=0; use_trash caches || echo D; }
t "--delete: caches permanent" "$(run dd)" D
da() { TRASHMODE=2; use_trash modules && echo T; use_trash trash || echo D; }
t "--trash: everything but trash target trashed" "$(run da | tr -d '\n')" TD
# 4 modules must be named node_modules inside a root
run safe_rm modules "$SB/home/Desktop/proj/node_modules/x" >/dev/null 2>&1; t "node_modules child ok" $? 0
run safe_rm modules "$SB/home/Desktop/proj" >/dev/null 2>&1; t "refuses project dir as modules" $? 1
# 5 control characters in names are refused
run safe_rm caches "$SB/home/Library/Caches/$(printf 'a\033[2Jb')" >/dev/null 2>&1; t "refuses escape sequence in path" $? 1
# 6 sanitiser strips terminal escapes and bidi
out=$(run san "$(printf 'x\033[31mred\033[0m\xe2\x80\xaeevil')"); t "san strips ESC" "$(printf '%s' "$out" | LC_ALL=C grep -c $'\033')" 0
t "san strips bidi override" "$(printf '%s' "$out" | LC_ALL=C grep -c $'\xe2\x80\xae')" 0
# 7 --root outside home / hidden dir / relative / symlink rejected
n=$(run bash -c 'CLI_ROOTS=(/etc /tmp relative "$HP/.ssh"); load_roots 2>/dev/null; echo ${#ROOTS[@]}'); t "bad roots rejected" "$n" 0
ln -s "$SB/outside" "$SB/home/linkroot"; n=$(run bash -c 'CLI_ROOTS=("$HP/linkroot"); load_roots 2>/dev/null; echo ${#ROOTS[@]}'); t "symlink root rejected" "$n" 0
# 8 world-writable roots file is ignored
mkdir -p "$SB/home/.config/dclean"; echo "$SB/home/Desktop" > "$SB/home/.config/dclean/roots"; chmod 666 "$SB/home/.config/dclean/roots"
n=$(run bash -c 'CLI_ROOTS=(); load_roots 2>/dev/null; echo ${#ROOTS[@]}'); t "world-writable roots file ignored" "$n" 0
# 9 root refusal and env hardening (real binary)
t "version prints" "$("$BIN" --version)" "dclean $(grep -m1 '^VERSION=' "$BIN" | cut -d= -f2)"
out=$(env HOME=/tmp "$BIN" --version 2>&1); t "forged HOME refused" "$(printf '%s' "$out" | grep -c 'does not match')" 1
t "no network tools used" "$(grep -vE '\.ssh' "$BIN" | grep -cE '\b(curl|wget|nc|scp|telnet)\b|[ (;|]ssh ' | tr -d ' ')" 0
t "no eval" "$(grep -cE '(^|[^a-z_])eval[ (]' "$BIN" | tr -d ' ')" 0
t "no sudo" "$(grep -cE '\bsudo\b' "$BIN" | tr -d ' ')" 1   # only the warning text
t "rm only in safe_rm and cleanup" "$(grep -nE '\brm -rf\b' "$BIN" | grep -vcE 'safe_rm\(\)|cleanup\(\)|#|rm -rf -- "\$PH"|rm -rf -- "\$WORK"')" 0
# 9b sensitive data is never deleted by user-data targets
mkdir -p "$SB/home/.Trash/proj"; echo "$PLACEHOLDER" > "$SB/home/.Trash/proj/.env"; echo x > "$SB/home/.Trash/proj/readme"
run safe_rm trash "$SB/home/.Trash/proj" >/dev/null 2>&1; t "trash folder with .env kept" "$([ -f "$SB/home/.Trash/proj/.env" ] && echo kept || echo lost)" kept
echo "$PLACEHOLDER" > "$SB/home/.Trash/id_rsa"; run safe_rm trash "$SB/home/.Trash/id_rsa" >/dev/null 2>&1; t "private key file kept" "$([ -f "$SB/home/.Trash/id_rsa" ] && echo kept || echo lost)" kept
echo ok > "$SB/home/.Trash/plain.txt"; run safe_rm trash "$SB/home/.Trash/plain.txt" >/dev/null 2>&1; t "plain trash file removed" "$([ -f "$SB/home/.Trash/plain.txt" ] && echo kept || echo gone)" gone
mkdir -p "$SB/home/Library/Caches/Brave"; echo "$PLACEHOLDER" > "$SB/home/Library/Caches/Brave/Cookies"; run safe_rm caches "$SB/home/Library/Caches/Brave" >/dev/null 2>&1; t "cache dir with cookies kept" "$([ -f "$SB/home/Library/Caches/Brave/Cookies" ] && echo kept || echo lost)" kept
mkdir -p "$SB/home/Desktop/proj/node_modules/pkg"; echo "$PLACEHOLDER" > "$SB/home/Desktop/proj/node_modules/pkg/test.pem"; run safe_rm modules "$SB/home/Desktop/proj/node_modules" >/dev/null 2>&1; t "node_modules with bundled test key still removable" "$([ -d "$SB/home/Desktop/proj/node_modules" ] && echo kept || echo gone)" gone
# worktree with a gitignored .env is KEEP
WR=$SB/home/Desktop/repo; mkdir -p "$WR"; ( cd "$WR" && git init -q -b main . && git -c user.email=a@b -c user.name=t commit -q --allow-empty -m i && git worktree add -q ../wtree -b w && echo '.env' > ../wtree/.gitignore && echo "$PLACEHOLDER" > ../wtree/.env )
wt_v() { wt_repos() { echo "$WR"; }; wt_collect; printf '%s\n' "${WT[@]}" | awk -F'\t' '{print $11}'; }
v=$(run wt_v); t "worktree with ignored .env is KEEP" "$v" KEEP
# 9c DRY RUN: nothing may be deleted or executed, for every purge target and every tool call
mk() { mkdir -p "$SB/home/Library/Caches/Yarn/a" "$SB/home/Library/Caches/Other/b" "$SB/home/Library/Logs/l" "$SB/home/Library/Developer/Xcode/DerivedData/d" \
  "$SB/home/.npm/_cacache/c" "$SB/home/.Trash/t" "$SB/home/Desktop/p/node_modules/m" "$SB/home/Desktop/p/.turbo/cache/k"
  : > "$SB/home/Desktop/Screenshot 1.png"; : > "$SB/home/Downloads/App.dmg"; echo x > "$SB/home/Library/Caches/Other/b/f"; echo x > "$SB/home/.Trash/t/f"; echo x > "$SB/home/Library/Logs/l/f"; }
mk
dry_all() { DRYRUN=1; local t; for t in turbo npm xcode devcaches logs modules caches shots installers trash; do clean_one "$t" >/dev/null 2>&1; done; }
snap() { find "$SB/home" \( -type f -o -type d \) | sort | shasum | cut -d' ' -f1; }
before=$(snap); run dry_all; after=$(snap); t "dry run: no target deletes anything" "$([ "$before" = "$after" ] && echo same || echo changed)" same
dry_tools() { DRYRUN=1; run_live touch "$SB/EXEC_LIVE"; run_ext npm --version >/dev/null 2>&1; }
run dry_tools >/dev/null 2>&1; t "dry run: run_live executes nothing" "$([ -e "$SB/EXEC_LIVE" ] && echo ran || echo safe)" safe
dry_rm() { DRYRUN=1; safe_rm caches "$SB/home/Library/Caches/Other"; echo $?; }
t "dry run: safe_rm reports ok but keeps data" "$(run dry_rm | tail -1)$([ -d "$SB/home/Library/Caches/Other" ] && echo kept)" "0kept"
dry_bad() { DRYRUN=1; safe_rm caches "$SB/home/.ssh" >/dev/null 2>&1; echo $?; }
t "dry run: still refuses forbidden paths" "$(run dry_bad)" 1
# flag works anywhere on the real binary and never needs a prompt
out=$("$BIN" clean npm -n 2>&1 </dev/null); t "dry run flag after target accepted" "$(printf '%s' "$out" | grep -cq 'nothing was deleted\|nothing to clean\|DRY RUN' && echo 1)" 1
out=$("$BIN" -n clean npm 2>&1 </dev/null); t "global -n accepted" "$(printf '%s' "$out" | grep -cq 'nothing was deleted\|nothing to clean\|DRY RUN' && echo 1)" 1
# 9d CLI conventions
t "no-color output has no escapes" "$("$BIN" --no-color help 2>&1 | LC_ALL=C grep -c $'\033')" 0
t "NO_COLOR honoured" "$(NO_COLOR=1 "$BIN" help 2>&1 | LC_ALL=C grep -c $'\033')" 0
t "zsh completion lists targets" "$("$BIN" completion zsh | grep -c 'caches')" 1
t "bash completion is valid bash" "$("$BIN" completion bash | bash -n && echo ok)" ok
"$BIN" completion fish >/dev/null 2>&1; t "completion bad shell exits 2" $? 2
"$BIN" bogus >/dev/null 2>&1; t "unknown command exits 2" $? 2
t "man page present" "$([ -s "$D/man/dclean.1" ] && echo yes)" yes
# 10 git hooks / fsmonitor in a hostile repo must not run
HR=$SB/home/Desktop/hostile; mkdir -p "$HR"; ( cd "$HR" && git init -q . && git config core.fsmonitor "touch $SB/PWNED_fsmonitor; echo" && mkdir -p .git/hooks && printf '#!/bin/sh\ntouch %s/PWNED_hook\n' "$SB" > .git/hooks/post-checkout && chmod +x .git/hooks/post-checkout && git -c user.email=a@b -c user.name=t commit -q --allow-empty -m i ); rm -f "$SB/PWNED_fsmonitor" "$SB/PWNED_hook"
run gitq -C "$HR" status --porcelain >/dev/null 2>&1; run gitq -C "$HR" worktree list >/dev/null 2>&1
t "hostile fsmonitor not executed" "$([ -e "$SB/PWNED_fsmonitor" ] && echo ran || echo safe)" safe
t "hostile hook not executed" "$([ -e "$SB/PWNED_hook" ] && echo ran || echo safe)" safe

rm -rf "$SB"
echo; echo "passed $pass, failed $failn"; [ $failn -eq 0 ]
