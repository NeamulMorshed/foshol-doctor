#!/usr/bin/env bash
# Blocks staged files over 1 MB — binaries belong in object storage (plan §5.5).
status=0
while IFS= read -r f; do
  [ -f "$f" ] || continue
  if [ "$(wc -c < "$f")" -gt 1048576 ]; then
    echo "too large (>1 MB): $f — store it in object storage and reference it by sha256"; status=1
  fi
done < <(git diff --cached --name-only --diff-filter=AM)
exit $status
