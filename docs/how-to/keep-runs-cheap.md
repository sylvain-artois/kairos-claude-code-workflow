# Keep runs cheap

> Each call a model makes reads its whole context again. A run gets expensive when contexts grow, not when code is hard.

That is why the cost of a conversation grows roughly with the **square** of its length, and why the advice below is about two things: shorter runs, and smaller files.

## Keep runs short

- **Three or four goals per chain, three or four stories per epic.** The conversation that drives them keeps every summary. On one measured chain of three goals, it was close to a third of the total. Past that, start a new session: the state is on disk, so it costs nothing to resume.
- **Two to eight rows per goal**, cheapest first. A yardstick that takes three minutes is measured three times less.
- **Verifiers that select.** `-k needs_session` in a round, never the whole suite, not even as an invariant. The run already does it once per round and once at the end.

You do not need to police rounds: each has a budget of about 60 tool calls, and one that overruns is stopped and resumed from its notes.

## Keep what agents read small

- **`CLAUDE.md`** is read by every agent, on every turn. Keep commands, conventions and traps. Move history and reasons to files opened on demand.
- **`spec.md` as an index.** One service's file was seen at more than 600 KB. [Split it into pages](document-your-services.md#move-an-old-specmd-into-pages).
- **Point at lines, not files.** `api/handlers.py:120` in a goal's *Terrain*, `docs/architecture.md#3-4` in a story. On one repository, the median story ordered about 80,000 tokens of reading, and the worst 271,000, because it named two whole files.
- **Keep pointers fresh.** Searching for code that moved is the most expensive reading there is.

## Reuse what works

`Recipes` in a goal's `STATE.md` holds the commands that work in your project: rebuilding, testing a part, starting the app. When the same recipe comes back goal after goal, move it to `CLAUDE.md`.

## Bend a command to your need

A command can also be named in plain language, as a frame for something it does not quite do:

```
Following /kairos:create-goal, turn the three failing scenarios in e2e/checkout/ into a goal,
one contract row per scenario, with invariants taken from the payment module.
```

Formats and safety stops still hold. You lose the argument parsing, so say "with push_mode manual" instead of typing the token, and check that the result has the shape the next command expects.
