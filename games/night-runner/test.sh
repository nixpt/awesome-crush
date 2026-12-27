#!/usr/bin/env bash
# games/night-runner checks. One "ok <name>" line per passing check; exits nonzero on any failure.
#   CRUSH_RUN       crush-run binary (default: crush-run on PATH)
#   UPDATE_GOLDEN=1 rewrites the golden files instead of comparing.
# The window (night_runner.crush) needs crush-gui and is not run here; its
# world and its pictures are.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CRUSH_RUN="${CRUSH_RUN:-crush-run}"
FAILS=0
ok() { echo "ok $1"; }
bad() { echo "FAIL $1: $2"; FAILS=$((FAILS + 1)); }

sim() {
    timeout 300 "$CRUSH_RUN" run --max-steps unlimited -L "$HERE" "$HERE/sim.crush" -- "$@" < /dev/null
}

# 1. the world and the view need no capability; the window only ui.* and the clock.
for f in night night_view; do
    if "$CRUSH_RUN" caps -L "$HERE" "$HERE/$f.crush" | grep -q "needs no grants"; then ok "$f needs no grants"
    else bad "$f needs no grants" "$("$CRUSH_RUN" caps -L "$HERE" "$HERE/$f.crush")"; fi
done
caps="$("$CRUSH_RUN" caps -L "$HERE" "$HERE/night_runner.crush" 2>&1)"
if echo "$caps" | grep -q -- "--time: time.now_ms" && echo "$caps" | grep -q "not available in this host: ui.next_event, ui.render, ui.title" \
    && [ "$(echo "$caps" | grep -c -- '^    --')" = 1 ]; then ok "the window asks for the clock and ui.* only"
else bad "window caps" "$caps"; fi

# 2. unit tests: the rules, the pilot on many seeds, the view.
if out="$(timeout 300 "$CRUSH_RUN" run --max-steps unlimited -L "$HERE" "$HERE/test_night.crush" < /dev/null)"; then
    ok "test_night ($(echo "$out" | tail -1))"
else bad "test_night" "$(echo "$out" | grep -v '^ok ')"; fi

# 3. runs against golden files: the pilot on two seeds, and a fixed key pattern.
for c in "pilot2027|--seed 2027 --pilot" "pilot5|--seed 5 --pilot --ticks 2000" "keys|--seed 9 --keys xxxxxxxxxxxx......................"; do
    name="${c%%|*}"; args="${c#*|}"
    # shellcheck disable=SC2086
    got="$(sim $args)"
    want="$HERE/golden/$name.out"
    if [ "${UPDATE_GOLDEN:-0}" = 1 ]; then printf '%s\n' "$got" > "$want"; ok "golden $name (rewritten)"; continue; fi
    if [ "$got" = "$(cat "$want")" ]; then ok "golden $name"
    else bad "golden $name" "$(diff <(printf '%s\n' "$got") "$want" | head -5)"; fi
done

# 4. an unknown option is refused.
if sim --bogus 1 >/dev/null 2>&1; then bad "unknown option" "was accepted"; else ok "unknown option refused"; fi

[ "$FAILS" -eq 0 ] && echo "NIGHT RUNNER CHECKS PASSED." || { echo "$FAILS FAILED"; exit 1; }
