# claude-status

An oh-my-zsh plugin that shows Claude API latency in your terminal prompt and Claude Code statusline.

## What It Does

- **Powerlevel10k segment** — auto-registered on the right prompt, no manual config needed
- **Claude Code statusline** — register with a single command
- **Background sampler** — macOS launchd job pings `api.anthropic.com:443` every 60s, no tokens consumed

### Latency levels

| Icon | Color | Condition |
|------|-------|-----------|
| bolt | Green | Normal — within 1 stdev of baseline |
| warning | Yellow | Elevated — 1–2 stdev above baseline |
| heartbeat | Red | Peak — > 2 stdev above baseline |
| shield | Grey | Unavailable — TCP timeout |
| exclamation (`api !` in the statusline) | Bright red | Error — the sampler failed 5 runs in a row, or the cache is older than 5 minutes (sampler stopped). Check `~/.claude/latency-sampler.log` |

The baseline is the median of samples taken at the same hour (+/-1) and weekday over the last 30 days. Requires 30+ samples before statistical thresholds activate.

---

## Sessions and RAM stats

Two-line layout; RAM and sessions close the second line:

```
giorgiosaud@host  ~
  Opus |  [████░░░░░░] 40% |  [█░░░░░░░░░] 12% (refill 23:00) |  217ms |  RAM 48% libre |  1 esperando · 3 trabadas
```

**ram** is the system's free memory (`kern.memorystatus_level`), colored by macOS memory pressure
(`kern.memorystatus_vm_pressure_level`): green normal, yellow warning, red critical. Pressure, not
the percentage, drives the color: macOS uses "free" RAM as cache, so a low number alone is not a
problem. Two `sysctl` reads, ~8 ms.

**Sessions** shows how many other Claude Code sessions need you. Silent when there is nothing to
attend — no stat at all, not a zero.

| Word | State | How to resolve |
|------|-------|----------------|
| esperando | interactive session with a dialog open (usually a permission prompt) | go to that terminal |
| trabada | background session stopped on a decision | `claude attach <id>` |

Detail on demand: `python3 sessions.py` prints a table with the resolving command per session.
The `sesiones` skill in `~/.claude/skills/` wraps it.

**Source** is `claude agents --json`. Interactive rows carry `status` and `waitingFor`; background
rows carry `state`. They are different field names for the same idea, and one session can appear
as both rows — the script dedups by `sessionId`, preferring the interactive one.

**Cache**: a single shared file in `$TMPDIR`, 10s TTL, atomic write, stale served on failure. The
call costs ~0.3s and every session renders its own statusline, so an uncached probe would be a
constant drip. Written in Python rather than jq only because macOS ships no `timeout(1)` and the
fetch needs a hard 2s cut.

**It will not catch** a session that went idle after a permission was *denied* — that state is
indistinguishable from an ordinary idle session in `claude agents --json`.

---

## Installation

### 1. Enable the plugin

In `~/.zshrc` (inside your `plugins=(...)` list):

```zsh
plugins=(
  ...
  claude-status
)
```

### 2. Reload

```zsh
exec zsh
```

That's it. The plugin will:
- Auto-register the `claude_latency` p10k segment on the right prompt
- Install the launchd job (`com.giorgiosaud.claude.latency`) to sample every 60 seconds

### 3. Register Claude Code statusline (optional, one-time)

```zsh
claude-status-register
```

This writes the statusline config to `~/.claude/settings.json`. Restart Claude Code to apply.

---

## Dependencies

All standard on macOS:

| Tool | Purpose |
|------|---------|
| `nc` | TCP latency measurement |
| `python3` | Log management and baseline calculation |
| `jq` | JSON parsing in statusline and segment |
| MesloLGS NF | Nerd Font required to render icons |

Install jq if missing: `brew install jq`

---

## File Layout

All scripts live in the plugin directory — nothing is copied outside.

| Plugin file | Purpose |
|-------------|---------|
| `claude-status.plugin.zsh` | Plugin init, p10k segment, auto-register |
| `latency-common.sh` | Shared cache reader (sourced by statusline + segment) |
| `latency-sampler.sh` | TCP ping + baseline calculation (run by launchd) |
| `statusline.sh` | Claude Code statusline renderer |
| `com.giorgiosaud.claude.latency.plist` | launchd job template |

### Runtime files (created automatically)

| File | Description |
|------|-------------|
| `~/.claude/latency_log.json` | Rolling 30-day sample history |
| `~/.claude/latency_cache.json` | Latest result read by prompt and statusline |
| `~/.claude/latency-sampler.log` | Sampler stdout/stderr; trimmed to its last 200 lines once it passes 256 KB |
| `~/.claude/latency_failures` | Consecutive failed sampler runs (reset by a good run) |
| `~/Library/LaunchAgents/com.giorgiosaud.claude.latency.plist` | Rendered launchd plist |

---

## Troubleshooting

**Segment not showing:**
- Run `p10k reload` — the auto-register runs on first `precmd` after p10k loads
- Verify: `print -l $POWERLEVEL9K_RIGHT_PROMPT_ELEMENTS` should include `claude_latency`

**Icons not rendering:**
- Confirm your terminal font is MesloLGS NF (or another Nerd Font)

**Cache not updating:**
- Check `launchctl list com.giorgiosaud.claude.latency` — if missing, run `exec zsh` to reinstall
- Check `~/.claude/latency-sampler.log` for errors
