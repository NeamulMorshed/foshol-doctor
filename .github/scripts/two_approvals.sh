#!/usr/bin/env bash
# Sensitive paths need a second approval (plan §5.3); rulesets cannot count approvals per path.
set -euo pipefail
repo=$1
pr=$2
sensitive='^(contracts/|backend/alembic/|mobile/packages/fd_data/lib/src/(db|sync)/|mobile/packages/fd_domain/lib/src/(decision|dosage)/)'

if ! gh api "repos/$repo/pulls/$pr/files" --paginate --jq '.[].filename' | grep -Eq "$sensitive"; then
  echo "no sensitive paths touched: one approval is enough"
  exit 0
fi

approvals=$(gh api "repos/$repo/pulls/$pr/reviews" --paginate \
  | jq -s 'add | map(select(.state != "COMMENTED")) | group_by(.user.login)
           | map(last) | map(select(.state == "APPROVED")) | length')
echo "sensitive paths touched; distinct current approvals: $approvals"
[ "$approvals" -ge 2 ]
