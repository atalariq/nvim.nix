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
  export XDG_RUNTIME_DIR="$case_dir/run"
  mkdir -p "$XDG_RUNTIME_DIR"
}

teardown() { rm -rf "$case_dir"; }

run() { (cd "$repo" && DOTFILES_TARGET="$home" bash ./scripts/link.sh "$@"); }

case_real_manifest_dry_run() {
  # The synthetic cases never read the tracked manifest, so a renamed source or
  # a nested destination would only fail on the owner's machine.
  setup
  out="$(
    cd "${script%/scripts/link.sh}" &&
      DOTFILES_TARGET="$home" XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
        bash scripts/link.sh --dry-run 2>&1
  )"
  check "the tracked manifest plans without conflicts" '[[ -n $out ]] && [[ $out != *"conflict"* ]]'
  check "no source is missing from the tracked manifest" '[[ $out != *"missing source"* ]]'
  teardown
}

case_fresh_and_idempotent() {
  setup
  run >/dev/null
  check "fresh install creates the link" '[[ -L $home/.config/app ]]'
  check "link points at the checkout" '[[ "$(readlink -- "$home/.config/app")" == "$repo/config/app" ]]'
  out="$(run)"
  check "second run reports the link as already owned" '[[ "$out" == *"ok "* ]]'
  check "second run creates no duplicate" '[[ "$(readlink -- "$home/.config/app")" == "$repo/config/app" ]]'
  teardown
}

case_real_file_is_backed_up() {
  setup
  mkdir -p "$home/.config"
  printf 'mine\n' >"$home/.config/app"
  run >/dev/null
  check "real file moved to a timestamped backup" 'ls "$home"/.config/app.pre-link.* >/dev/null 2>&1'
  check "backup keeps the original content" 'grep -q mine "$home"/.config/app.pre-link.*'
  check "destination is now the link" '[[ -L $home/.config/app ]]'
  teardown
}

case_dangling_link_is_taken_over() {
  setup
  mkdir -p "$home/.config"
  ln -s "$case_dir/does-not-exist" "$home/.config/app"
  run >/dev/null
  check "dangling link replaced" '[[ "$(readlink -- "$home/.config/app")" == "$repo/config/app" ]]'
  teardown
}

case_store_link_is_taken_over() {
  setup
  local store
  store="$(readlink -f "$(command -v bash)")"
  if [[ $store != /nix/store/* ]]; then
    pass
    teardown
    return
  fi
  mkdir -p "$home/.config"
  ln -s "$store" "$home/.config/app"
  run >/dev/null
  check "store link replaced" '[[ "$(readlink -- "$home/.config/app")" == "$repo/config/app" ]]'
  teardown
}

case_foreign_symlink_aborts() {
  setup
  mkdir -p "$home/.config" "$case_dir/elsewhere"
  ln -s "$case_dir/elsewhere" "$home/.config/app"
  if run >/dev/null 2>"$case_dir/err"; then fail "foreign symlink should conflict"; else pass; fi
  check "foreign symlink survives" '[[ "$(readlink -- "$home/.config/app")" == "$case_dir/elsewhere" ]]'
  check "conflict names the path" 'grep -q "occupied by another symlink" "$case_dir/err"'
  teardown
}

case_undo_only_removes_owned_links() {
  setup
  run >/dev/null
  rm "$home/.config/app"
  ln -s "$case_dir/user-link" "$home/.config/app"
  run --undo >/dev/null
  check "user replacement survives undo" '[[ "$(readlink -- "$home/.config/app")" == "$case_dir/user-link" ]]'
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
  mkdir -p "$home/.config"
  printf 'mine\n' >"$home/.config/app"
  run --dry-run >/dev/null
  check "dry run keeps the real file" '[[ -f $home/.config/app && ! -L $home/.config/app ]]'
  teardown
}

case_rejects_nested_and_duplicate() {
  setup
  printf 'config/app\t.config/app\nconfig/app/file.txt\t.config/app/file.txt\n' >"$repo/link-manifest.tsv"
  if run >/dev/null 2>"$case_dir/err"; then fail "nested destinations should fail"; else pass; fi
  check "nested message" 'grep -q "nested destinations" "$case_dir/err"'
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
  # The installer's one deliberate relaxation: an operator who knows the parent
  # link can opt in instead of editing the manifest.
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

case_fresh_and_idempotent
case_real_manifest_dry_run
case_real_file_is_backed_up
case_dangling_link_is_taken_over
case_store_link_is_taken_over
case_foreign_symlink_aborts
case_undo_only_removes_owned_links
case_dry_run_changes_nothing
case_rejects_nested_and_duplicate
case_rejects_parent_symlink_escape
case_missing_source_fails
case_rejects_escaping_destination
case_spaces_in_paths

printf '%d checks, %d failure(s)\n' "$checks" "$failures"
((failures == 0))
