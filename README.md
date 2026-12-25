# Rich Statusline for Claude Code

A drop-in [Claude Code](https://docs.anthropic.com/claude/docs/claude-code) statusline that shows:

```
Opus 5.6 | development | Context 17% | Session 39% | Resets in 2h 9m
```

| Segment | What it is | Field Claude Code sends |
|---|---|---|
| Model | The model you're using | `model.display_name` |
| Dir | Basename of the current working dir | `workspace.current_dir` |
| **Context %** | Tokens in this conversation vs. the model's context window | `context_window.current_usage` and `context_window.context_window_size` |
| **Session %** | How much of your 5-hour limit is used | `rate_limits.five_hour.used_percentage` |
| **Resets in** | Time until the 5-hour window rolls over | `rate_limits.five_hour.resets_at` |

Session % and Resets in are Claude Code's own numbers for the 5-hour limit you see in `/usage` (not heuristics, not `ccusage`).

## How it works

Claude Code sends all of this to the script as JSON on stdin ([docs](https://code.claude.com/docs/en/statusline)). The script reads it with one `jq` call and prints the line. No network calls, no credentials, no cache files.

A render takes about 20 ms, no matter how long the session is.

## Install

1. Drop the script wherever you want and make it executable:

   ```bash
   curl -fsSL https://raw.githubusercontent.com/lanche86/claude-code-rich-statusline/main/statusline-command.sh \
     -o ~/.claude/statusline-command.sh
   chmod +x ~/.claude/statusline-command.sh
   ```

2. Point Claude Code at it in `~/.claude/settings.json`:

   ```json
   {
     "statusLine": {
       "type": "command",
       "command": "/Users/YOUR_USERNAME/.claude/statusline-command.sh"
     }
   }
   ```

That's it. Claude Code picks up the setting as soon as you save the file.

### Upgrading from the first version

Run step 1 again. The script no longer reads the macOS keychain or calls the API, so you can also:

- remove `"Bash(security find-generic-password:*)"` from `permissions.allow` in `~/.claude/settings.json`
- delete `~/.claude/statusline-cache`

## Requirements

- Claude Code 2.1.80 or newer (that's when it started sending `rate_limits`)
- `bash` and `jq`
- A claude.ai subscription for Session % and Resets in. With an API key, those two are left out.

Tested on macOS. Nothing in the script is macOS-only.

## Gotchas worth knowing

- Context % is hidden until the first reply and right after `/compact`. Session % and Resets in are hidden until the first reply. Claude Code doesn't send those numbers before that.
- `context_window.used_percentage` looks like a shortcut, but since 2.1.336 it counts against your auto-compact window, like `/context`. If that's the number you want, use that field instead.
- Don't calculate context from the transcript file. It takes 2.6 s on a 333 MB transcript, and Claude Code cancels a statusline that's still running when the next update comes in.
- End the script with `exit 0`. Claude Code blanks the statusline if the script exits with an error.

## Configuration

Each segment is a few lines of bash, and the color codes are right above the output section. Edit and re-save — no restart needed; Claude Code re-executes the script on every update.

## License

[MIT](./LICENSE)
