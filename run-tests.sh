#!/usr/bin/env bash
# Run every program in the collection and check its documented outcome.
# One "ok <name>" line per passing check; exits nonzero on any failure.
#
#   CRUSH_RUN  crush-run binary (default: crush-run on PATH, else crush)
#
# The v2 games have their own golden/CLI/polish suite in games/v2/test.sh.
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT" || exit 1

CRUSH_RUN="${CRUSH_RUN:-}"
if [ -z "$CRUSH_RUN" ]; then
    if command -v crush-run >/dev/null 2>&1; then
        CRUSH_RUN=crush-run
    elif command -v crush >/dev/null 2>&1; then
        CRUSH_RUN=crush
    else
        echo "run-tests: neither crush-run nor crush is on PATH (set CRUSH_RUN=)" >&2
        exit 1
    fi
fi

FAILS=0
OUT=""
ERR=""
RC=0

ok() { echo "ok $1"; }
bad() { echo "FAIL $1: $2"; FAILS=$((FAILS + 1)); }

# run_prog <file> [extra crush-run args...]: capture stdout in OUT, stderr in ERR, exit in RC.
run_prog() {
    local file="$1"; shift
    local errf; errf="$(mktemp)"
    OUT="$(timeout 120 "$CRUSH_RUN" run --max-steps 50000000 "$@" "$file" < /dev/null 2> "$errf")"
    RC=$?
    ERR="$(cat "$errf")"
    rm -f "$errf"
}

run_ok() { # run_ok <name> <file>
    run_prog "$2"
    if [ "$RC" -eq 0 ]; then
        ok "$1 exits 0"
    else
        bad "$1 exits 0" "rc=$RC: ${ERR:0:200}"
    fi
}

has() { # has <check> <fixed string> (must appear somewhere in OUT)
    if printf '%s\n' "$OUT" | grep -qF -- "$2"; then
        ok "$1"
    else
        bad "$1" "missing '$2' (rc=$RC): ${ERR:0:160}"
    fi
}

has_line() { # has_line <check> <exact line> (must appear as a whole line in OUT)
    if printf '%s\n' "$OUT" | grep -Fxq -- "$2"; then
        ok "$1"
    else
        bad "$1" "missing line '$2' (rc=$RC): ${ERR:0:160}"
    fi
}

fails_with() { # fails_with <check> <file> <stderr substring>
    run_prog "$2"
    if [ "$RC" -ne 0 ] && printf '%s\n' "$ERR" | grep -qF -- "$3"; then
        ok "$1"
    else
        bad "$1" "rc=$RC, stderr: ${ERR:0:200}"
    fi
}

# ---------------------------------------------------------------------------
# games/*.crush -- documented outcomes from README.md
# ---------------------------------------------------------------------------

run_ok blackjack games/blackjack.crush
has "blackjack header" "Blackjack table -- six deterministic rounds"
if [ "$(printf '%s\n' "$OUT" | grep -c '^round ')" = 6 ]; then
    ok "blackjack plays six rounds"
else
    bad "blackjack plays six rounds" "round count is not 6"
fi
has "blackjack closes at 120" "final bankroll: 120"

run_ok blackjack-interactive games/blackjack_interactive.crush
has "blackjack-interactive banner" "Starting bankroll: \$100"
has "blackjack-interactive leaves on EOF" "You leave the table with \$100."

run_ok breakout games/breakout.crush
has "breakout final score" "final score: 140"

run_ok fifteen-puzzle games/fifteen_puzzle.crush
has "fifteen-puzzle scramble" "scramble: 30 seeded-LCG legal moves"
has "fifteen-puzzle solves in 6 moves" "solved in 6 moves."

run_ok game-of-life games/game_of_life.crush
has "game-of-life header" "Conway's Game of Life -- 5x5, blinker seed, dead border (no wrap)"
has "game-of-life reaches gen 6" "gen 6:"

run_ok lights-out games/lights_out.crush
has "lights-out solves in 8 moves" "board solved in 8 moves"

run_ok pong games/pong.crush
has "pong final frame" "left: 0    right: 0    frame: 240"
has "pong draws" "draw 0-0"

run_ok pong-deepseek games/pong-deepseek.crush
has "pong-deepseek final score" "time's up — final score: left 0 : 0 right"

run_ok rps-tournament games/rps_tournament.crush
has "rps Cycler scores 14" "Cycler  14 pts ##############"
has "rps champion" "champion: Cycler!"

run_ok tictactoe games/tictactoe.crush
has "tictactoe draws" "game over: draw"

# ---------------------------------------------------------------------------
# Interpreters and parsers
# ---------------------------------------------------------------------------

run_ok forth forth/forth.crush
has_line "forth stack arithmetic .s" "stack(1): 49 "
has_line "forth stack arithmetic ." "49"
has_line "forth fibonacci 55" "55"
has_line "forth factorial 5040" "5040"
has_line "forth FizzBuzz" "FizzBuzz"
has_line "forth wordset smoke -2" "-2"

run_ok brainfuck brainfuck/brainfuck.crush
has_line "brainfuck Hello World!" "Hello World!"
has_line "brainfuck A-Z" "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
has_line "brainfuck 0-9" "0123456789"

run_ok caison-parsor caison/caison-parsor.crush
has_line "caison version line" "caison 1.0"
has "caison sample name" '"name": "avalanche"'
has "caison confidence" '"$confidence": 0.8'
has "caison semantic key" '"billing or refund issues": "route to support"'
has "caison synthesize" '"$synthesize": "a complimentary color to #3366cc"'

# ---------------------------------------------------------------------------
# agents/log-triage -- declared capabilities, refusal, tampered variants, walkthrough
# ---------------------------------------------------------------------------

LT=agents/log-triage

if [ "$(basename "$CRUSH_RUN")" = "crush-run" ]; then
    CAPS="$(timeout 60 "$CRUSH_RUN" caps "$LT/log_triage.crush" 2>&1)"
    if printf '%s\n' "$CAPS" | grep -qF "declares: fs.list, fs.cat, time.now_iso" \
        && printf '%s\n' "$CAPS" | grep -qF -- "--fs: fs.cat, fs.list" \
        && printf '%s\n' "$CAPS" | grep -qF -- "--time: time.now_iso" \
        && ! printf '%s\n' "$CAPS" | grep -qF -- "--net:"; then
        ok "log-triage caps lists exactly its fs and time grants"
    else
        bad "log-triage caps lists exactly its fs and time grants" "${CAPS:0:200}"
    fi
    CAPS_T="$(timeout 60 "$CRUSH_RUN" caps "$LT/tampered/declared.crush" 2>&1)"
    if printf '%s\n' "$CAPS_T" | grep -qF -- "--net: net.http_post"; then
        ok "log-triage tampered caps exposes net.http_post"
    else
        bad "log-triage tampered caps exposes net.http_post" "${CAPS_T:0:200}"
    fi
else
    echo "skip log-triage caps checks (needs crush-run; CRUSH_RUN is $(basename "$CRUSH_RUN"))"
fi

fails_with "log-triage refuses to run without grants" "$LT/log_triage.crush" \
    "needs capabilities this run does not grant; nothing was run"
if [ -z "$OUT" ]; then
    ok "log-triage refusal prints nothing on stdout"
else
    bad "log-triage refusal prints nothing on stdout" "stdout was not empty"
fi

fails_with "log-triage undeclared net call does not compile" "$LT/tampered/undeclared.crush" \
    "uses a capability not declared in @capabilities: net.http_post"

fails_with "log-triage declared net call is refused by grants" "$LT/tampered/declared.crush" \
    "--net: net.http_post"

# The README walkthrough's sample logs are not committed yet (see open PR #5),
# so build an equivalent temp directory and check the tool's documented output.
TMP_LOGS="$(mktemp -d)"
trap 'rm -rf "$TMP_LOGS"' EXIT
cat > "$TMP_LOGS/api.log" <<'EOF'
2026-01-01T00:00:01Z INFO api started
2026-01-01T00:00:02Z INFO ready
2026-01-01T00:00:03Z WARN slow request
2026-01-01T00:00:04Z ERROR db timeout after 5000ms
2026-01-01T00:00:05Z ERROR db timeout after 5000ms
2026-01-01T00:00:06Z ERROR db timeout after 5000ms
2026-01-01T00:00:07Z ERROR upstream payments returned 502
EOF
cat > "$TMP_LOGS/worker.log" <<'EOF'
2026-01-01T00:00:01Z INFO worker started
2026-01-01T00:00:02Z INFO worker ready
2026-01-01T00:00:03Z WARN retrying
2026-01-01T00:00:04Z ERROR upstream payments returned 502
EOF
echo "not a log file; log_triage skips it" > "$TMP_LOGS/notes.txt"

run_prog "$LT/log_triage.crush" --fs --fs-root "$TMP_LOGS" --time
if [ "$RC" -eq 0 ]; then
    ok "log-triage walkthrough exits 0"
else
    bad "log-triage walkthrough exits 0" "rc=$RC: ${ERR:0:200}"
fi
has_line "log-triage api.log counts" "api.log        info   2  warn   1  error   4"
has_line "log-triage worker.log counts" "worker.log     info   2  warn   1  error   1"
has_line "log-triage summary" "2 files, 5 errors, 2 distinct:"
has_line "log-triage top error" "    3x  db timeout after 5000ms"
has_line "log-triage second error" "    2x  upstream payments returned 502"
if printf '%s\n' "$OUT" | grep -qF "notes.txt"; then
    bad "log-triage skips non-.log files" "notes.txt appeared in the report"
else
    ok "log-triage skips non-.log files"
fi

if [ "$FAILS" -ne 0 ]; then
    echo "FAILED: $FAILS check(s)"
    exit 1
fi
echo "all checks passed"
