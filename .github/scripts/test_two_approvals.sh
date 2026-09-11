#!/usr/bin/env bash
# Exercises two_approvals.sh against a fake `gh` that serves canned PR files and reviews.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
bin=$(mktemp -d)
trap 'rm -rf "$bin"' EXIT

cat > "$bin/gh" <<'EOF'
#!/usr/bin/env bash
case "$2" in
  */files) printf '%s' "$FAKE_FILES" | jq -r '.[].filename' ;;
  */reviews) printf '%s' "$FAKE_REVIEWS" ;;
esac
EOF
chmod +x "$bin/gh"

fail=0
check() {
  local name=$1 files=$2 reviews=$3 want=$4 solo=${5:-} got
  if FAKE_FILES=$files FAKE_REVIEWS=$reviews SOLO_MODE=$solo PATH="$bin:$PATH" "$here/two_approvals.sh" o/r 1 >/dev/null; then got=0; else got=1; fi
  if [ "$got" = "$want" ]; then echo "ok    $name"; else echo "FAIL  $name (exit $got, want $want)"; fail=1; fi
}

docs='[{"filename":"README.md"}]'
contract='[{"filename":"contracts/events/v1/event-envelope.schema.json"}]'
one='[{"user":{"login":"a"},"state":"APPROVED"}]'
two='[{"user":{"login":"a"},"state":"APPROVED"},{"user":{"login":"b"},"state":"APPROVED"}]'
same_twice='[{"user":{"login":"a"},"state":"APPROVED"},{"user":{"login":"a"},"state":"APPROVED"}]'
withdrawn='[{"user":{"login":"a"},"state":"APPROVED"},{"user":{"login":"b"},"state":"APPROVED"},{"user":{"login":"b"},"state":"CHANGES_REQUESTED"}]'

check "non-sensitive PR passes with one approval"   "$docs"     "$one"        0
check "contract PR fails with one approval"         "$contract" "$one"        1
check "contract PR passes with two people"          "$contract" "$two"        0
check "the same person twice counts once"           "$contract" "$same_twice" 1
check "a later change request withdraws approval"   "$contract" "$withdrawn"  1
check "solo mode: contract PR passes with one"      "$contract" "$one"        0 true
check "solo mode off: contract PR still needs two"  "$contract" "$one"        1 false
exit $fail
