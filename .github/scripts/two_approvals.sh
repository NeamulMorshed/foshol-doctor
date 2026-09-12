#!/usr/bin/env bash
# Sensitive paths need a second approval (plan §5.3); rulesets cannot count approvals per path.
# SOLO_MODE (repo variable) drops the sensitive-path threshold to 1 while no second
# reviewer is available. Unset/false restores the normal 2-reviewer gate. See
# decisions/ for the dated deviation note; revert when a second dev joins.
set -euo pipefail
repo=$1
pr=$2
solo_mode=${SOLO_MODE:-false}
sensitive='^(contracts/|backend/alembic/|mobile/packages/fd_data/lib/src/(db|sync)/|mobile/packages/fd_domain/lib/src/(decision|dosage)/)'

# Read the whole list before matching. Piping gh into `grep -q` let grep exit early, gh die of
# SIGPIPE, and pipefail turn a sensitive large PR (or any gh error) into "nothing sensitive".
files=$(gh api "repos/$repo/pulls/$pr/files" --paginate --jq '.[].filename')
if ! grep -Eq "$sensitive" <<<"$files"; then
  echo "no sensitive paths touched: one approval is enough"
  exit 0
fi

if [ "$solo_mode" = "true" ]; then
  required=1
  echo "SOLO_MODE active: sensitive-path threshold lowered to 1 approval"
else
  required=2
fi

approvals=$(gh api "repos/$repo/pulls/$pr/reviews" --paginate \
  | jq -s 'add | map(select(.state != "COMMENTED")) | group_by(.user.login)
           | map(last) | map(select(.state == "APPROVED")) | length')
echo "sensitive paths touched; distinct current approvals: $approvals (required: $required)"
[ "$approvals" -ge "$required" ]
