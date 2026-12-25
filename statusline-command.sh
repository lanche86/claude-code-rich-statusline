#!/usr/bin/env bash
# Claude Code statusline.
#
# Layout:
#   <model> | <dir> | Context X% | Session Y% | Resets in Zh Wm
#
# Everything comes from the JSON Claude Code sends on stdin: no network calls, no
# credentials, no cache files. Fields: https://code.claude.com/docs/en/statusline
#
# Context X%
#   Tokens of the last API response (input + cache_read + cache_creation) divided
#   by the size of the context window. Hidden until the first response, and right
#   after /compact.
#   - Don't read $transcript_path for this: it takes 2.6s on a 333 MB session, and
#     Claude Code cancels a statusline that is still running when the next update
#     comes in.
#   - .context_window.used_percentage is not the same number: since v2.1.336 it
#     counts against the auto-compact window, like /context.
#
# Session Y% and "Resets in"
#   .rate_limits.five_hour: used_percentage (0-100) and resets_at (unix epoch
#   seconds). Claude Code sends them for claude.ai subscriptions, after the first
#   response of a session. Hidden when they are missing.

input=$(cat)

# One jq call for all fields. They are split on \x1f instead of tabs, because bash
# merges empty fields when it splits on whitespace.
IFS=$'\x1f' read -r model cwd tokens window session_pct reset_epoch < <(
  printf '%s' "$input" | jq -r '
    (.context_window.current_usage // {}) as $usage
    | (.rate_limits.five_hour // {}) as $limit
    | [ (.model.display_name // .model.id // ""),
        (.workspace.current_dir // .cwd // ""),
        (($usage.input_tokens // 0)
          + ($usage.cache_read_input_tokens // 0)
          + ($usage.cache_creation_input_tokens // 0)),
        (.context_window.context_window_size // 0),
        ($limit.used_percentage | if type == "number" then . + 0.5 | floor else "" end),
        ($limit.resets_at | if type == "number" then floor else "" end) ]
    | map(tostring) | join("\u001f")' 2>/dev/null
)

dir=$(basename "$cwd")

context_segment=""
if [[ "$tokens" =~ ^[1-9][0-9]*$ && "$window" =~ ^[1-9][0-9]*$ ]]; then
  context_segment="Context $(( (tokens * 100 + window / 2) / window ))%"
fi

session_segment=""
if [[ "$session_pct" =~ ^[0-9]+$ ]]; then
  session_segment="Session ${session_pct}%"
fi

reset_segment=""
now_epoch=$(date +%s)
if [[ "$reset_epoch" =~ ^[0-9]+$ ]] && [ "$reset_epoch" -gt "$now_epoch" ]; then
  remaining=$(( reset_epoch - now_epoch ))
  hours=$(( remaining / 3600 ))
  minutes=$(( (remaining % 3600) / 60 ))
  if [ "$hours" -gt 0 ]; then
    reset_segment="Resets in ${hours}h ${minutes}m"
  else
    reset_segment="Resets in ${minutes} min"
  fi
fi

MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
YELLOW='\033[0;33m'
DIM='\033[2m'
RESET='\033[0m'

# Build output: model | dir | context% | session% | reset
sep=" ${DIM}|${RESET} "
printf "${MAGENTA}%s${RESET}" "$model"
printf "${sep}${CYAN}%s${RESET}" "$dir"
[ -n "$context_segment" ] && printf "${sep}%s" "$context_segment"
[ -n "$session_segment" ] && printf "${sep}%s" "$session_segment"
[ -n "$reset_segment" ] && printf "${sep}${YELLOW}%s${RESET}" "$reset_segment"

# Claude Code blanks the statusline when the script exits with an error, and the
# last test above fails whenever there is no reset time to show.
exit 0
