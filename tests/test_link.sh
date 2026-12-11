#!/usr/bin/env bash
# Behaviour tests for scripts/link.sh. Each case builds a throwaway repository
# and home so the real $HOME is never touched.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
script="$here/../scripts/link.sh"
failures=0
checks=0

pass() { checks=$((checks + 1)); }
fail() {
  checks=$((checks + 1))
  failures=$((failures + 1))
  printf 'FAIL: %s\n' "$1" >&2
}
check() { if eval "$2"; then pass; else fail "$1"; fi; }

setup() {
  case_dir="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-link-test.XXXXXX")"
  repo="$case_dir/repo"
  home="$case_dir/home"
  mkdir -p "$repo/scripts" "$repo/config/app/sub" "$home"
  cp "$script" "$repo/scripts/link.sh"
  printf 'app\n' >"$repo/config/app/file.txt"
  printf 'nested\n' >"$repo/config/app/sub/child.txt"
  printf 'config/app\t.config/app\n' >"$repo/link-manifest.tsv"
  # Isolate the lock directory from concurrent cases.
  export XDG_RUNTIME_DIR="$case_dir/run"
  mkdir -p "$XDG_RUNTIME_DIR"
}

teardown() { rm -rf "$case_dir"; }

run() { (cd "$repo" && DOTFILES_TARGET="$home" bash ./scripts/link.sh "$@"); }

case_fresh_and_idempotent() {
  setup
  run >/dev/null
  check "fresh install creates the directory link" '[[ -L $home/.config/app ]]'
  check "link points at the checkout" '[[ "$(readlink -- "$home/.config/app")" == "$repo/config/app" ]]'
  out="$(run)"
  check "second run reports the link as already owned" '[[ "$out" == *"ok "* ]]'
  check "second run creates no duplicate" '[[ "$(readlink -- "$home/.config/app")" == "$repo/config/app" ]]'
  teardown
}

case_conflict_aborts_everything() {
  setup
  mkdir -p "$home/.config"
  printf 'mine\n' >"$home/.config/app"
  if run >/dev/null 2>"$case_dir/err"; then
    fail "conflict should exit non-zero"
  else pass; fi
  check "real file is untouched" '[[ -f $home/.config/app && ! -L $home/.config/app ]]'
  check "conflict message names the path" 'grep -q "occupied by a real file" "$case_dir/err"'
  # A second, clean destination must not be created either.
  printf 'config/app\t.config/app\nconfig/app/file.txt\t.config/other.txt\n' >"$repo/link-manifest.tsv"
  printf 'x\n' >"$home/blocker"
  if run >/dev/null 2>&1; then fail "second conflict should exit non-zero"; else pass; fi
  check "no partial install after abort" '[[ ! -e $home/.config/other.txt ]]'
  teardown
}

case_foreign_symlink_is_not_replaced() {
  setup
  mkdir -p "$home/.config"
  ln -s /tmp/somewhere-else "$home/.config/app"
  if run >/dev/null 2>&1; then fail "foreign symlink should conflict"; else pass; fi
  check "foreign symlink survives" '[[ "$(readlink -- "$home/.config/app")" == "/tmp/somewhere-else" ]]'
  teardown
}

case_dangling_foreign_symlink_conflicts() {
  setup
  mkdir -p "$home/.config"
  ln -s "$case_dir/does-not-exist" "$home/.config/app"
  if run >/dev/null 2>&1; then fail "dangling foreign symlink should conflict"; else pass; fi
  check "dangling link survives" '[[ -L $home/.config/app ]]'
  teardown
}

case_undo_only_removes_owned_links() {
  setup
  run >/dev/null
  rm "$home/.config/app"
  ln -s /tmp/user-link "$home/.config/app"
  run --undo >/dev/null
  check "user replacement survives undo" '[[ "$(readlink -- "$home/.config/app")" == "/tmp/user-link" ]]'
  rm "$home/.config/app"
  run >/dev/null
  run --undo >/dev/null
  check "owned link removed by undo" '[[ ! -e $home/.config/app && ! -L $home/.config/app ]]'
  run --undo >/dev/null
  check "second undo is a no-op" '[[ ! -e $home/.config/app ]]'
  teardown
}

case_dry_run_changes_nothing() {
  setup
  run --dry-run >/dev/null
  check "dry run creates nothing" '[[ ! -e $home/.config/app && ! -L $home/.config/app ]]'
  teardown
}

case_rejects_nested_and_duplicate() {
  setup
  printf 'config/app\t.config/app\nconfig/app/file.txt\t.config/app/file.txt\n' >"$repo/link-manifest.tsv"
  if run >/dev/null 2>"$case_dir/err"; then fail "nested destinations should fail"; else pass; fi
  check "nested message" 'grep -q "nested destinations" "$case_dir/err"'
  check "nothing created for nested manifest" '[[ ! -e $home/.config/app ]]'
  printf 'config/app\t.config/app\nconfig/app\t.config/app\n' >"$repo/link-manifest.tsv"
  if run >/dev/null 2>"$case_dir/err"; then fail "duplicate destinations should fail"; else pass; fi
  check "duplicate message" 'grep -q "duplicate destination" "$case_dir/err"'
  teardown
}

case_rejects_parent_symlink_escape() {
  setup
  mkdir -p "$case_dir/outside"
  ln -s "$case_dir/outside" "$home/.config"
  if run >/dev/null 2>"$case_dir/err"; then fail "symlinked parent should fail"; else pass; fi
  check "escape message" 'grep -q "parent is a symlink" "$case_dir/err"'
  check "nothing written outside" '[[ -z "$(ls -A "$case_dir/outside")" ]]'
  run --allow-external-parents >/dev/null
  check "explicit opt-in allows the parent" '[[ -L $case_dir/outside/app ]]'
  teardown
}

case_missing_source_fails() {
  setup
  printf 'config/missing\t.config/missing\n' >"$repo/link-manifest.tsv"
  if run >/dev/null 2>"$case_dir/err"; then fail "missing source should fail"; else pass; fi
  check "missing source message" 'grep -q "missing source" "$case_dir/err"'
  teardown
}

case_rejects_escaping_destination() {
  setup
  printf 'config/app\t../escape\n' >"$repo/link-manifest.tsv"
  if run >/dev/null 2>&1; then fail "escaping destination should fail"; else pass; fi
  check "nothing created above the target" '[[ ! -e $case_dir/escape ]]'
  teardown
}

case_spaces_in_paths() {
  setup
  home="$case_dir/home with space"
  mkdir -p "$home"
  run >/dev/null
  check "space-containing target links" '[[ -L "$home/.config/app" ]]'
  teardown
}

case_takeover_only_with_flag() {
  setup
  mkdir -p "$home/.config" "$case_dir/store/app"
  ln -s "$case_dir/store/app" "$home/.config/app"
  if run >/dev/null 2>&1; then fail "store link should conflict without takeover"; else pass; fi
  check "store link kept by default" '[[ "$(readlink -- "$home/.config/app")" == "$case_dir/store/app" ]]'
  # --takeover-store only accepts /nix/store paths, which cannot be faked here.
  if run --takeover-store >/dev/null 2>&1; then fail "non-store link must not be taken over"; else pass; fi
  teardown
}

case_undo_from_manifest_removal() {
  setup
  run >/dev/null
  printf '# empty\n' >"$repo/link-manifest.tsv"
  run --undo >/dev/null
  check "removing an entry from the manifest keeps the old link" '[[ -L $home/.config/app ]]'
  teardown
}

case_fresh_and_idempotent
case_conflict_aborts_everything
case_foreign_symlink_is_not_replaced
case_dangling_foreign_symlink_conflicts
case_undo_only_removes_owned_links
case_dry_run_changes_nothing
case_rejects_nested_and_duplicate
case_rejects_parent_symlink_escape
case_missing_source_fails
case_rejects_escaping_destination
case_spaces_in_paths
case_takeover_only_with_flag
case_undo_from_manifest_removal

printf '%d checks, %d failure(s)\n' "$checks" "$failures"
((failures == 0))
