#!/usr/bin/env bash
# Link this repository's config into a home directory without Nix.
#
#   ./scripts/link.sh              link every path in link-manifest.tsv
#   ./scripts/link.sh --dry-run    print the plan; change nothing
#   ./scripts/link.sh --undo       remove only the links this manifest owns
#
# The same manifest drives the Hjem declarations in modules/hjem, so the Nix
# and non-Nix installs cannot disagree about which file belongs where.
#
# Safety model: preflight the whole manifest, then mutate. A conflict anywhere
# aborts before the first link is created. Only links this script would create
# are ever removed, and a destination is owned only while it is a symlink whose
# stored target is exactly the manifest source.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
target="${DOTFILES_TARGET:-$HOME}"
manifest="$root/link-manifest.tsv"
mode="link"
dry_run=0
takeover_store=0
allow_external_parents=0

usage() {
  sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'
  exit "${1:-1}"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) dry_run=1 ;;
    --undo) mode="undo" ;;
    --takeover-store) takeover_store=1 ;;
    --allow-external-parents) allow_external_parents=1 ;;
    --manifest)
      [[ $# -ge 2 ]] || usage 1
      manifest="$2"
      shift
      ;;
    --target)
      [[ $# -ge 2 ]] || usage 1
      target="$2"
      shift
      ;;
    -h|--help) usage 0 ;;
    *) printf 'unknown option: %s\n' "$1" >&2; usage 1 ;;
  esac
  shift
done

[[ -f "$manifest" ]] || { printf 'missing manifest: %s\n' "$manifest" >&2; exit 1; }
[[ -d "$target" ]] || { printf 'missing target directory: %s\n' "$target" >&2; exit 1; }
command -v ln >/dev/null || { printf 'ln is required\n' >&2; exit 1; }

# Lexical absolute-path normalisation. Symlinks are deliberately not resolved:
# ownership is decided by the literal link value, not by where it points today.
lexnorm() {
  local p="$1" part
  local -a parts out=()
  [[ $p == /* ]] || p="$PWD/$p"
  IFS=/ read -ra parts <<<"$p"
  for part in "${parts[@]}"; do
    case "$part" in
      ''|.) ;;
      ..)
        if ((${#out[@]})); then unset 'out[${#out[@]}-1]'; fi
        ;;
      *) out+=("$part") ;;
    esac
  done
  local IFS=/
  printf '/%s' "${out[*]}"
}

target_abs="$(lexnorm "$target")"
[[ "$target_abs" != "/" ]] || { printf 'refusing to use / as the target\n' >&2; exit 1; }

# One run per target. mkdir is atomic and works without flock, which macOS
# lacks. A stale directory is removed only when its recorded process is gone.
lock_dir="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/dotfiles-link-$(printf '%s' "$target_abs" | cksum | cut -d' ' -f1).lock"
acquire_lock() {
  if ! mkdir "$lock_dir" 2>/dev/null; then
    local held
    held="$(cat "$lock_dir/pid" 2>/dev/null || true)"
    if [[ -n $held ]] && kill -0 "$held" 2>/dev/null; then
      printf 'another link run (pid %s) holds %s\n' "$held" "$lock_dir" >&2
      exit 1
    fi
    rm -rf "$lock_dir"
    mkdir "$lock_dir" || { printf 'cannot lock %s\n' "$lock_dir" >&2; exit 1; }
  fi
  printf '%s\n' "$$" >"$lock_dir/pid"
  trap 'rm -rf "$lock_dir"' EXIT
}
acquire_lock

src_paths=()
dst_paths=()
conflicts=()
actions=()

add_conflict() {
  conflicts+=("$1")
}

while IFS=$'\t' read -r src dst extra || [[ -n ${src:-} ]]; do
  src="${src%$'\r'}"
  dst="${dst%$'\r'}"
  [[ -z $src || $src == \#* ]] && continue
  [[ -n ${extra:-} ]] && add_conflict "malformed line (expected source<TAB>destination): $src"
  if [[ -z ${dst:-} ]]; then
    add_conflict "missing destination for $src"
    continue
  fi
  if [[ $dst == /* || $dst == .. || $dst == ../* || $dst == */../* || $dst == */.. ]]; then
    add_conflict "destination must stay below the target: $dst"
    continue
  fi

  src_abs="$(lexnorm "$root/$src")"
  dst_abs="$(lexnorm "$target_abs/$dst")"
  if [[ $dst_abs != "$target_abs"/* ]]; then
    add_conflict "destination escapes the target: $dst"
    continue
  fi

  src_paths+=("$src_abs")
  dst_paths+=("$dst_abs")
done <"$manifest"

# Reject nested or duplicate destinations: two entries would fight over the
# same file or directory, and the install order would silently decide the owner.
for i in "${!dst_paths[@]}"; do
  for j in "${!dst_paths[@]}"; do
    ((i < j)) || continue
    a="${dst_paths[i]}"
    b="${dst_paths[j]}"
    if [[ $a == "$b" ]]; then
      add_conflict "duplicate destination: ${a#"$target_abs"/}"
    elif [[ $a == "$b"/* || $b == "$a"/* ]]; then
      add_conflict "nested destinations: ${a#"$target_abs"/} and ${b#"$target_abs"/}"
    fi
  done
done

# Nearest existing ancestor: if it is a symlink, the destination would land
# outside this home without the operator noticing.
target_real="$(cd -P -- "$target_abs" && pwd -P)"
external_parent() {
  local dir="$1" real
  while [[ ! -e $dir && ! -L $dir ]]; do
    dir="$(dirname "$dir")"
    [[ $dir != "/" ]] || return 1
  done
  real="$(cd -P -- "$dir" 2>/dev/null && pwd -P)" || return 1
  [[ $real != "$target_real" && $real != "$target_real"/* ]]
}

if [[ $mode == link ]]; then
  for i in "${!src_paths[@]}"; do
    src_abs="${src_paths[i]}"
    dst_abs="${dst_paths[i]}"
    rel="${dst_abs#"$target_abs"/}"

    if [[ ! -e $src_abs ]]; then
      add_conflict "missing source: ${src_abs#"$root"/}"
      continue
    fi
    if [[ -L $dst_abs && "$(readlink -- "$dst_abs")" == "$src_abs" ]]; then
      actions+=("ok|$rel|$src_abs")
      continue
    fi
    if [[ -L $dst_abs ]]; then
      if ((takeover_store)) && [[ "$(readlink -- "$dst_abs")" == /nix/store/* ]]; then
        actions+=("takeover|$rel|$src_abs")
      else
        add_conflict "occupied by another symlink: $rel -> $(readlink -- "$dst_abs")"
      fi
      continue
    fi
    if [[ -e $dst_abs ]]; then
      add_conflict "occupied by a real file or directory: $rel"
      continue
    fi
    if ((!allow_external_parents)) && external_parent "$(dirname "$dst_abs")"; then
      add_conflict "parent is a symlink, so the link would land outside the target: $rel"
      continue
    fi
    actions+=("link|$rel|$src_abs")
  done
else
  for i in "${!dst_paths[@]}"; do
    dst_abs="${dst_paths[i]}"
    src_abs="${src_paths[i]}"
    rel="${dst_abs#"$target_abs"/}"
    if [[ -L $dst_abs && "$(readlink -- "$dst_abs")" == "$src_abs" ]]; then
      actions+=("remove|$rel|$src_abs")
    elif [[ -e $dst_abs || -L $dst_abs ]]; then
      actions+=("keep|$rel|$src_abs")
    fi
  done
fi

if ((${#conflicts[@]})); then
  printf 'refusing to change anything; %d conflict(s):\n' "${#conflicts[@]}" >&2
  printf '  %s\n' "${conflicts[@]}" >&2
  exit 2
fi

if ((${#actions[@]} == 0)); then
  printf 'nothing to do in %s\n' "$target_abs"
  exit 0
fi

for action in "${actions[@]}"; do
  IFS='|' read -r kind rel src_abs <<<"$action"
  dst_abs="$target_abs/$rel"
  case "$kind" in
    ok) printf 'ok       %s\n' "$rel" ;;
    link)
      if ((dry_run)); then
        printf 'link     %s\n' "$rel"
      else
        mkdir -p "$(dirname "$dst_abs")"
        ln -s -- "$src_abs" "$dst_abs"
        printf 'linked   %s\n' "$rel"
      fi
      ;;
    takeover)
      if ((dry_run)); then
        printf 'takeover %s\n' "$rel"
      else
        rm -- "$dst_abs"
        ln -s -- "$src_abs" "$dst_abs"
        printf 'takeover %s\n' "$rel"
      fi
      ;;
    remove)
      if ((dry_run)); then
        printf 'remove   %s\n' "$rel"
      else
        rm -- "$dst_abs"
        printf 'removed  %s\n' "$rel"
      fi
      ;;
    keep) printf 'kept     %s (not a link this manifest owns)\n' "$rel" ;;
  esac
done
