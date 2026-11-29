# Marathon — a Claude Code skill that survives usage limits

**Run one long task across usage-limit resets, hands-off.** Marathon makes
[Claude Code](https://claude.com/claude-code) keep going on big, multi-hour or
multi-day jobs instead of dying when you hit the 5-hour or weekly usage limit. It
watches your usage, pauses *before* the wall, sleeps until the window resets, and
then resumes the task automatically — looping across as many windows as the work
needs.

> Think "render this 200-clip video batch overnight" or "refactor the whole
> monorepo" — start it once, walk away, come back when it's done.

<p align="center">
  <img src="assets/demo.svg" alt="Marathon pausing at the usage limit and auto-resuming after the window resets" width="100%">
</p>

<!--
Keywords: claude code skill, claude usage limit, claude code auto resume,
claude 5-hour limit reset, claude weekly limit, long running task, overnight
agent, rate limit auto continue, claude code agent skill, anthropic usage limit.
-->

## Why

When a Claude Code session hits the usage limit, the turn just ends. Nothing
resumes on its own. People script retry loops around the CLI to cope. Marathon
does it from *inside* the session, and crucially it **pauses before** the limit
rather than crashing into it:

- **Sleeping costs zero usage.** The rate limit counts model inference, not
  wall-clock time. A background `sleep` counting down to the reset burns nothing.
- **It auto-resumes with full context.** When the sleep ends, the session wakes
  itself on a fresh window and continues exactly where it left off.
- **It loops.** Approach the limit again → pause again → resume again. That's what
  lets a single task span many windows, even several days.

## Especially useful in the Claude desktop app

The terminal CLI can sit at its "resets at HH:MM" prompt and retry when the window
refreshes, so an unattended run there has at least a crude way to continue. **The
Claude desktop app has no such auto-continue** — when you hit the usage limit the
turn just ends, and the task stays stopped until you come back and manually tell it
to keep going. For a long, overnight, or multi-day job that means babysitting the
session and catching each reset yourself.

Marathon fills that gap. It pauses *before* the limit, sleeps until the window
resets, and resumes on its own — turning the desktop app into something that can run
a genuinely long task hands-off, which it can't do out of the box.

## How it works

```
work a chunk ─▶ check usage ─▶ < 90%  ──────────────▶ keep working
                    │
                    ├─ ≥ 90% ─▶ poll after every chunk (fast mode)
                    │
                    └─ ≥ 95% ─▶ sleep until reset + 5 min  ─▶ (0 usage) ─▶ wake ─▶ resume
                                 (binding window: 5-hour or weekly)
```

1. **Checkpoint polling.** Between chunks of work it reads the session's usage
   (both the 5-hour and weekly windows).
2. **Speeds up past 90%** so it never overshoots.
3. **At 95%** it launches a background timer (`wait_for_reset.sh`) that sleeps
   until the binding window's reset `+5 min` drift, then stops working.
4. **On wake** it confirms the window actually reset and continues the task.
5. **Repeats** until the task is genuinely done.

## Install

Copy the `marathon` skill into your Claude Code skills directory:

```bash
git clone https://github.com/cybersgk/claude-marathon-skill.git
cp -R claude-marathon-skill/skills/marathon ~/.claude/skills/marathon
chmod +x ~/.claude/skills/marathon/wait_for_reset.sh
```

Restart Claude Code (or your session) so it picks up the new skill.

## Usage

It's **opt-in** — it never runs on its own. Start a big task and say so:

```
marathon this: render all 200 clips in ./batch and stitch the final cut
```

or just `/marathon` alongside your task. Claude pins the task, works in chunks,
and handles every pause/resume for you. To stop, tell it to stop.

## Requirements

- **Claude Code** (CLI or the Claude desktop app) with a usage tool that reports
  plan windows and reset times. In the desktop app this is the built-in
  `mcp__ccd_session_mgmt__get_usage`. Without such a tool, Marathon falls back to a
  plain background sleep timed to a reset you supply.
- **The machine stays on and the app stays open** — a background `sleep` only fires
  while the session host is alive. This is not a cloud scheduler; it's a local wait.

## Notes & limits

- **Weekly cap.** If the *weekly* limit is what you hit, the pause lasts until the
  weekly reset — potentially days. Marathon tells you clearly rather than vanishing.
- **Overage/extra usage.** If you have overage billing enabled, work may continue
  past the window (spending money) instead of pausing. Turn it off for true
  cost-free pausing.
- **One task per marathon.** It's not for CI/PR watching or trivial jobs.

## Repo layout

```
skills/marathon/
  SKILL.md           # the behaviour protocol Claude follows
  wait_for_reset.sh  # background timer: sleeps until a reset, then wakes the session
```

## License

MIT — see [LICENSE](LICENSE).
