#!/usr/bin/env bash
# Link this repository's config into a home directory without Nix.
#
#   ./scripts/link.sh              link every path in link-manifest.tsv
#   ./scripts/link.sh --dry-run    print the plan; change nothing
#   ./scripts/link.sh --undo       remove only the links this manifest owns
#   ./scripts/link.sh --allow-external-parents
#                                  link even when a parent directory is a
#                                  symlink that points outside the target
#
# Destinations come from link-manifest.tsv, the same file Hjem reads. Preflight
# runs over the whole manifest before the first mutation. A real file is moved
# to <path>.pre-link.<UTC timestamp> and replaced; a dangling link or a link
# into /nix/store is taken over; any other foreign symlink aborts the run.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
target="${DOTFILES_TARGET:-$HOME}"
manifest="$root/link-manifest.tsv"
mode="link"
dry_run=0
allow_external_parents=0

usage() {
  sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
  exit "${1:-1}"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) dry_run=1 ;;
    --undo) mode="undo" ;;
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

# Lexical absolute-path normalisation. Ownership is the literal link value, not
# where it points today.
lexnorm() {
  local p="$1" part
  local -a parts out=()
  [[ $p == /* ]] || p="$PWD/$p"
  IFS=/ read -ra parts <<<"$p"
  for part in "${parts[@]}"; do
    case "$part" in
      ''|.) ;;
      ..) if ((${#out[@]})); then unset 'out[${#out[@]}-1]'; fi ;;
      *) out+=("$part") ;;
    esac
  done
  local IFS=/
  printf '/%s' "${out[*]}"
}

target_abs="$(lexnorm "$target")"
[[ "$target_abs" != "/" ]] || { printf 'refusing to use / as the target\n' >&2; exit 1; }
target_real="$(cd -P -- "$target_abs" && pwd -P)"

lock_dir="${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}/dotfiles-link-$(printf '%s' "$target_abs" | cksum | cut -d' ' -f1).lock"
if ! mkdir "$lock_dir" 2>/dev/null; then
  held="$(cat "$lock_dir/pid" 2>/dev/null || true)"
  if [[ -n $held ]] && kill -0 "$held" 2>/dev/null; then
    printf 'another link run (pid %s) holds %s\n' "$held" "$lock_dir" >&2
    exit 1
  fi
  rm -rf "$lock_dir"
  mkdir "$lock_dir"
fi
printf '%s\n' "$$" >"$lock_dir/pid"
trap 'rm -rf "$lock_dir"' EXIT

# A destination under a symlinked parent would land outside the home.
external_parent() {
  local dir="$1" real
  while [[ ! -e $dir && ! -L $dir ]]; do
    dir="$(dirname "$dir")"
    [[ $dir != "/" ]] || return 1
  done
  real="$(cd -P -- "$dir" 2>/dev/null && pwd -P)" || return 1
  [[ $real != "$target_real" && $real != "$target_real"/* ]]
}

src_paths=()
dst_paths=()
actions=()
conflicts=()

while IFS=$'\t' read -r src dst extra || [[ -n ${src:-} ]]; do
  src="${src%$'\r'}"
  dst="${dst%$'\r'}"
  [[ -z $src || $src == \#* ]] && continue
  [[ -n ${extra:-} ]] && conflicts+=("malformed line (source<TAB>destination): $src")
  if [[ -z ${dst:-} ]]; then
    conflicts+=("missing destination for $src")
    continue
  fi
  if [[ $dst == /* || $dst == .. || $dst == ../* || $dst == */../* || $dst == */.. ]]; then
    conflicts+=("destination must stay below the target: $dst")
    continue
  fi
  src_abs="$(lexnorm "$root/$src")"
  dst_abs="$(lexnorm "$target_abs/$dst")"
  if [[ $dst_abs != "$target_abs"/* ]]; then
    conflicts+=("destination escapes the target: $dst")
    continue
  fi
  src_paths+=("$src_abs")
  dst_paths+=("$dst_abs")
done <"$manifest"

for i in "${!dst_paths[@]}"; do
  for j in "${!dst_paths[@]}"; do
    ((i < j)) || continue
    a="${dst_paths[i]}"
    b="${dst_paths[j]}"
    if [[ $a == "$b" ]]; then
      conflicts+=("duplicate destination: ${a#"$target_abs"/}")
    elif [[ $a == "$b"/* || $b == "$a"/* ]]; then
      conflicts+=("nested destinations: ${a#"$target_abs"/} and ${b#"$target_abs"/}")
    fi
  done
done

if [[ $mode == link ]]; then
  for i in "${!src_paths[@]}"; do
    src_abs="${src_paths[i]}"
    dst_abs="${dst_paths[i]}"
    rel="${dst_abs#"$target_abs"/}"

    if [[ ! -e $src_abs ]]; then
      conflicts+=("missing source: ${src_abs#"$root"/}")
      continue
    fi
    if [[ -L $dst_abs ]]; then
      current="$(readlink -- "$dst_abs")"
      if [[ $current == "$src_abs" ]]; then
        actions+=("ok|$rel|$src_abs")
      elif [[ ! -e $dst_abs || $current == /nix/store/* ]]; then
        actions+=("takeover|$rel|$src_abs")
      else
        conflicts+=("occupied by another symlink: $rel -> $current")
      fi
      continue
    fi
    if [[ -e $dst_abs ]]; then
      actions+=("backup|$rel|$src_abs")
      continue
    fi
    if ((!allow_external_parents)) && external_parent "$(dirname "$dst_abs")"; then
      conflicts+=("parent is a symlink, so the link would land outside the target: $rel")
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
    backup)
      if ((dry_run)); then
        printf 'backup   %s (move aside, then link)\n' "$rel"
      else
        mv -- "$dst_abs" "$dst_abs.pre-link.$(date -u +%Y%m%dT%H%M%SZ)"
        ln -s -- "$src_abs" "$dst_abs"
        printf 'backed up and linked %s\n' "$rel"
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
