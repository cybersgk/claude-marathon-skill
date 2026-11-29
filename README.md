# Marathon — a Claude Code skill that survives usage limits

[![License: MIT](https://img.shields.io/github/license/cybersgk/claude-marathon-skill?color=blue)](LICENSE)
[![GitHub stars](https://img.shields.io/github/stars/cybersgk/claude-marathon-skill?style=social)](https://github.com/cybersgk/claude-marathon-skill/stargazers)
![Claude Code](https://img.shields.io/badge/Claude%20Code-skill-8A63D2)

**Run one long task across *many* usage-limit resets, hands-off.**
[Claude Code](https://claude.com/claude-code) now auto-continues after a usage limit
resets — but it **stops after three consecutive continuations**, and the desktop
app's auto-continue only covers the 5-hour session limit, not the weekly one.
Marathon is for the jobs that outlast that: it watches your usage, pauses *before*
the wall, sleeps until the window resets, and resumes automatically — looping across
as **many** windows as the work needs, 5-hour and weekly alike.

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

## How this differs from Claude Code's built-in auto-continue

Since v2.1.234 (Aug 2026) Claude Code has a native **"Auto-continue when limits
reset"** feature — on by default in interactive claude.ai sessions, with a checkbox
on the desktop app's session-limit card. For most people that's enough, and you may
not need this skill at all. Marathon exists for the cases the built-in feature
deliberately doesn't cover:

| | Built-in auto-continue | Marathon |
|---|---|---|
| Resumes after a reset | ✅ | ✅ |
| Consecutive windows | **Stops after 3**, then asks you to intervene | **Unlimited** — loops until the task is done |
| Weekly limit | Desktop card doesn't offer it | Handles 5-hour **and** weekly |
| When it waits | Reactively, *at* the wall | Proactively, pausing *before* at ~95% |
| Scope | Any session, automatic | Opt-in, for one declared long task |

So: for a quick overflow into the next window, use the built-in feature. For a
**multi-day** job that spans more than three resets, or one that will hit the
**weekly** cap, that's what Marathon is for.

> Note: the built-in desktop checkbox and the CLI's `/config` "Continue
> automatically at usage limit" setting are separate toggles. Marathon sits on top
> of whatever you've set and keeps going past the 3-continuation cap.

### Why the mechanism works

- **Sleeping costs zero usage.** The rate limit counts model inference, not
  wall-clock time. A background `sleep` counting down to the reset burns nothing.
- **It resumes with full context.** When the sleep ends, the session wakes itself on
  a fresh window and continues exactly where it left off.
- **It loops without a cap.** Approach the limit again → pause again → resume again,
  for as many windows as the task needs.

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
