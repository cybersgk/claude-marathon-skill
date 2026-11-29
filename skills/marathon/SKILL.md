---
name: marathon
description: Run a large or long-running task across usage-limit windows without stopping. INVOKE ONLY when the user explicitly asks (e.g. "marathon this", "/marathon", "run this across usage limits", "keep going even if usage resets", "this might take days"). Never default to it. Checkpoint-polls this session's usage, pauses before the limit, sleeps until the window resets, then auto-resumes — repeating across as many 5-hour (or weekly) windows as the task needs.
---

# Marathon — usage-aware auto-resume for long tasks

Keep working on one big task across multiple usage-limit resets. Sleeping between
windows costs **zero** usage (no inference runs while a background `sleep` counts
down), and the background-task exit notification re-invokes this session with full
context, so the task resumes on a fresh window. This repeats indefinitely until
the task is done or the user stops it.

**Invoke only when asked.** This is opt-in per task, never the default.

## Requirements

- A session with a usage tool that reports plan windows with `percentUsed` and a
  `resetsAt` timestamp. In Claude Code / the Claude desktop app this is
  `mcp__ccd_session_mgmt__get_usage` (session_id `self`). If no such tool exists in
  the session, say so and fall back to a plain background `sleep` timed to a reset
  the user supplies.
- The machine stays on and the app stays open — a background `sleep` only fires
  while the session host is alive.

## State to hold (in conversation context; it survives the sleep/resume)

At invocation, pin these so every resume knows what to continue:
- **TASK**: one-line description of the long task + where the real work/output lives.
- **PROGRESS**: what's done / what's next (update it before each sleep).
- **POLL_MODE**: `normal` (<90%) or `fast` (>=90%).

Also write a backstop state file at
`~/.claude/skills/marathon/.marathon-state.md` (TASK + PROGRESS + last status),
refreshed before each sleep, in case context is ever lost.

## The loop

1. **Do a chunk of the task.** Real work between checks — don't poll for its own sake.

2. **Checkpoint-poll usage** with the usage tool (session_id `self`). Look at BOTH
   windows: the 5-hour limit and the weekly (all-models) limit.
   - `normal` mode (both < 90%): poll about every 4–6 work chunks.
   - `fast` mode (either >= 90%): poll after **every** chunk, and announce in one line
     that you've switched to fast polling.

3. **Trigger at >= 95%** on *either* window (the **binding** one — whichever is >= 95%):
   - Take that window's `resetsAt` (ISO8601). If **both** are over, pick the one that
     resets **latest** (sleeping to the earlier one wouldn't clear the other).
   - Update PROGRESS + the state file.
   - Launch the waiter in the **background**:
     ```bash
     ~/.claude/skills/marathon/wait_for_reset.sh "<resetsAt>" 300
     ```
     Run it as a background process. The `300` is 5 min drift past reset.
   - Say one line: what's paused, which window, and the resume time. Then **stop** —
     do no more work this turn. The sleep burns no usage.

4. **On wake** (the background task exits with `MARATHON_WINDOW_RESET`):
   - Re-check usage to confirm the binding window actually dropped (fresh window
     should read low). If it's still high (woke too early / clock drift), sleep again
     to the new `resetsAt` — do **not** burn the fresh budget on a false start.
   - Reset POLL_MODE to `normal`, announce resume in one line, continue the task from
     PROGRESS. The loop repeats: this is what makes it span many windows / many days.

5. **Finish:** when the task is genuinely complete, delete the state file, report the
   result plainly (what was produced, how many windows it spanned), and stop the loop.

## Guardrails

- **Weekly cap is real.** If the weekly window is the binding one at 95%, the sleep is
  until the *weekly* reset (could be days) — say so clearly; don't silently vanish.
- **Act before the wall.** 95% is the latest safe trigger; if a single chunk is big and
  you're already at ~90% with a far reset, trigger early rather than risk slamming the
  hard limit mid-turn (if the real limit hits, you can't even run the turn that would
  start the waiter).
- **The machine must stay on and the app open** for the background sleep to fire. State
  this once at invocation. If extra/overage usage is enabled, note that overage spend
  may let work continue past the window instead of pausing — ask which the user wants.
- Don't use this for CI/PR watching or trivial tasks. One task per marathon.
- **Relation to built-in auto-continue.** Claude Code (v2.1.234+) natively waits and
  resumes after a limit resets, but stops after **three** consecutive continuations,
  and the desktop card covers only the 5-hour limit, not weekly. Marathon's point is
  to keep going *past* that 3-window cap and across the weekly limit. If a task will
  clearly fit within ~3 resets, tell the user the built-in feature already handles it
  and this skill isn't needed.
