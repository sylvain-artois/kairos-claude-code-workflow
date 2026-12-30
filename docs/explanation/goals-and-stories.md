# Goals and stories

> Kairos has two ways to go from an intention to a pull request. The goal is the default. The story is for when the path itself matters.

## What you decide, what the agent decides

With a **story**, you trace the path. Someone wrote a PRD, cut it, listed acceptance criteria and named the files to read. The agent follows.

With a **goal**, you fix the destination and the walls. You say what must be true at the end, what must not change on the way, and how a script can tell. The agent finds the route.

```mermaid
flowchart LR
    A[You: contract and walls] --> B[A round of work] --> C[measure.sh]
    C -- red --> B
    C -- green --> D[Judge, review, security]
    D -- findings --> B
    D -- nothing left --> E[Tests, commit, pull request]
```

## Why the goal comes first

**A plan ages, a finish line does not.** Stories are written before the code they describe. By the third one, the first has changed the terrain, and somebody has to update the plan. "`/login` answers 302 to `/`" is still right whatever happened in between.

**The agent is good at finding the path.** Much of the work in a story is deciding in advance what an agent would discover by reading the code. That effort is better spent on the question only you can answer: what counts as done?

**Progress is measured, not declared.** A story closes when an agent has ticked its criteria and the gates agree. A goal closes when a script you approved, and that was red before the run, turns green. It is harder to be wrong about that.

**The proof stays.** `measure.sh` is archived with the goal and still runs next year.

## What a goal costs you

The effort moves to the front. A vague yardstick gives a run that is green and wrong, and a broken one gives a run that never ends. Writing five rows that say what you mean takes thought. If you cannot write them, you have learned that the objective is not clear yet, and no workflow will settle that for you.

A goal also has no backlog to show. Nobody can follow it card by card.

## When a story is the better tool

- **The path is the point**: a migration that must happen in a given order, a refactoring where the shape of the code matters more than any behavior.
- **Somebody else follows the work**: a teammate, a client, an issue tracker.
- **The work is best cut before it starts**, and handed out.
- **The end cannot be checked** by a command or by a clear rubric.

You can mix them in one project. They share `spec.md`, the gates and the documentation. A PRD can become a goal with `/kairos:create-goal --from-prd`.

## What both have in common

- **One configuration.** Everything about your project is in [`spec.md`](../reference/spec.md). Kairos has no other settings file and no cache in your repository.
- **Services.** A project is a list of services, and each run declares which ones it may touch. Anything else stops it.
- **The same end.** Tests, code review, security review if you want it, commit, documentation, archive, push. [Why gates leave proof](gates.md).
- **You keep the last word.** Kairos opens nothing for you behind your back and never merges.
