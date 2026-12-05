#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
patterns=(
  'clairvoyant' 'thinkpad-x13' 'macmini-lab' '/home/atalariq' '/Users/praktikan'
  'sk-[A-Za-z0-9]{20,}' 'xox[baprs]-' 'ghp_[A-Za-z0-9]{20,}' 'BEGIN (OPENSSH|RSA|AGE) PRIVATE KEY'
)
status=0
for pattern in "${patterns[@]}"; do
  if grep -rInE --exclude-dir=.git --exclude-dir=result --exclude=check-public.sh -- "$pattern" .; then
    printf 'public check: forbidden pattern matched: %s\n' "$pattern" >&2
    status=1
  fi
done
if ! command -v gitleaks >/dev/null 2>&1; then
  printf 'public check: gitleaks is required\n' >&2
  status=1
elif ! gitleaks dir . --config .gitleaks.toml --redact --no-banner; then
  status=1
fi
[ -f LICENSE ] || { printf 'public check: LICENSE is missing\n' >&2; status=1; }
[ "$status" -eq 0 ] && printf 'public check: clean\n'
exit "$status"
