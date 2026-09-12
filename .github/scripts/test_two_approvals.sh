#!/usr/bin/env bash
# Exercises two_approvals.sh against a fake `gh` that serves canned PR files and reviews.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
bin=$(mktemp -d)
trap 'rm -rf "$bin"' EXIT

cat > "$bin/gh" <<'EOF'
#!/usr/bin/env bash
case "$2" in
  */files)
    [ -n "${FAKE_FAIL:-}" ] && exit 1
    # FAKE_FILLER pads the list past the pipe buffer, like a real 250-file PR does.
    printf '%s' "$FAKE_FILES" | jq -r '.[].filename'
    if [ -n "${FAKE_FILLER:-}" ]; then seq "$FAKE_FILLER" | sed 's|^|docs/filler-|'; fi ;;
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
FAKE_FILLER=20000 check "a large contract PR is still gated" "$contract" "[]" 1 true
FAKE_FAIL=1 check "a files API error fails closed" "$contract" "$two" 1
exit $fail
