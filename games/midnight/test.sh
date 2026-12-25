#!/usr/bin/env bash
# games/midnight checks. One "ok <name>" line per passing check; exits nonzero on any failure.
#   CRUSH_RUN       crush-run binary (default: crush-run on PATH)
#   UPDATE_GOLDEN=1 rewrites the golden files instead of comparing.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CRUSH_RUN="${CRUSH_RUN:-crush-run}"
FAILS=0
ok() { echo "ok $1"; }
bad() { echo "FAIL $1: $2"; FAILS=$((FAILS + 1)); }

show() {
    timeout 300 "$CRUSH_RUN" run --time --max-steps unlimited --max-wall-ms unlimited -L "$HERE" \
        "$HERE/midnight.crush" -- --headless --fps 0 "$@" < /dev/null
}

# 1. canvas needs no capability at all.
if "$CRUSH_RUN" caps "$HERE/canvas.crush" | grep -q "needs no grants"; then ok "canvas needs no grants"
else bad "canvas needs no grants" "$("$CRUSH_RUN" caps "$HERE/canvas.crush")"; fi

# 2. canvas unit tests, renderers replayed on a virtual terminal.
if out="$(timeout 300 "$CRUSH_RUN" run --max-steps unlimited -L "$HERE" "$HERE/test_canvas.crush" < /dev/null)"; then
    ok "test_canvas ($(echo "$out" | tail -1))"
else bad "test_canvas" "$(echo "$out" | grep -v '^ok ')"; fi

# 3. the show: per-second digests against golden files.
for c in "seed2027|--seed 2027" "seed5|--seed 5" "year2030-small|--seed 11 --year 2030 --size 64x40"; do
    name="${c%%|*}"; args="${c#*|}"
    # shellcheck disable=SC2086
    got="$(show $args)"
    want="$HERE/golden/$name.out"
    if [ "${UPDATE_GOLDEN:-0}" = 1 ]; then printf '%s\n' "$got" > "$want"; ok "golden $name (rewritten)"; continue; fi
    if [ "$got" = "$(cat "$want")" ]; then ok "golden $name"
    else bad "golden $name" "$(diff <(printf '%s\n' "$got") "$want" | head -5)"; fi
done

# 4. same seed twice is the same show; another seed is not.
a="$(show --seed 3 | tail -1)"; b="$(show --seed 3 | tail -1)"; c="$(show --seed 4 | tail -1)"
if [ "$a" = "$b" ] && [ "$a" != "$c" ]; then ok "same seed, same show; new seed, new show"
else bad "determinism" "seed3: $a / $b, seed4: $c"; fi

# 5. an unknown option is refused.
if show --bogus 1 >/dev/null 2>&1; then bad "unknown option" "was accepted"; else ok "unknown option refused"; fi

[ "$FAILS" -eq 0 ] && echo "MIDNIGHT CHECKS PASSED." || { echo "$FAILS FAILED"; exit 1; }
