# Write a goal that converges

> A goal run is as good as its yardstick. This guide helps you write a contract that agents can reach, and that means what you meant.

```
/kairos:create-goal "sign-in lands on the dashboard, and no session lookup outside the two auth routes"
/kairos:create-goal --from-prd project-management/prds/sign-in-flow.md
/kairos:create-goal project-management/goals/sign-in/GOAL.md        # from a draft you wrote
```

The command drafts, runs the yardstick on today's code, and saves only when you agree. Every field is in the [goal reference](../reference/goals.md); a complete one is in [the example](../examples/goal-example.md).

## Say what holds, not what to do

Write what is true when the work is done. Leave the route to the agent.

| Instead of | Write |
|---|---|
| "Refactor the session code" | "The session is looked up on `/login` and `/callback` only" |
| "Sign-in works better" | "`GET /login` with a valid session answers 302 to `/`" |
| "Add tests" | "An expired token is refused, and a test pins it" |

Put `file:line` pointers and known causes under *Terrain*. They are starting points, not instructions.

## Choose the cheapest verifier that captures the fact

| If the fact is | Use | Example |
|---|---|---|
| text that must be absent or present | `grep` | `absent 'not open yet' dashboard/src` |
| what the app answers | `probe` | `302 → /` on `$BASE/login` |
| behavior a test can pin | `test` | `tests_api -k needs_session` |
| a matter of judgment | `judge`, always with a threshold | "formal register on every step, zero exceptions" |

Prefer `grep` and `probe` when they say the same thing as a test: those rows are yours, while a test will be written by the agent during the run and audited afterwards. Order rows from the cheapest to the slowest, because the agent measures after every change.

## Make the verifier cover the whole sentence

If the assertion says "every page", the command must visit every page. Otherwise the agent makes the command green, the evaluator reads the sentence, and the round between them is wasted. Narrow the sentence or widen the command.

## Write the walls

Ask what would annoy you if it changed on the way: a public API, a flag nobody should add, a directory that is out of bounds. Each becomes an **invariant**, checked after every round. An invariant must be green today. If it is red, it is a precondition: fix it first.

When the goal touches sign-in, rights, payments, uploads or an address a user supplies, raise `security_level` in `GOAL.md` ([security levels](../reference/security-levels.md)) and add one or two security invariants, such as "every route this goal adds answers 401 without a session".

## Read the first measure closely

Every contract row must be red **for the right reason**: the thing does not exist yet. A row that is red because a command is wrong, a port is closed or a value was misread will stay red whatever the agent writes, and the yardstick is locked once the run starts. This is the most common way to lose a night.

- `rc=127` or `no such path`: the row is broken. Fix it now.
- A row comparing with today's data: run the reading half alone and check it returns something complete.
- A row already green: tighten or drop it.

## Keep addresses in variables

`create-goal` gives every address a default you can override: `BASE=${MEASURE_BASE_URL:-http://localhost:3000}`. Keep it that way. A hard-coded port measures your main clone from every worktree.

## Size it

- Two to eight contract rows that share one objective. More than eight, or two objectives: write two goals and [chain them](run-goals.md#run-several-goals-in-a-row).
- `rounds`: about twice the number of row groups, one group per service.
- `depends_on`: the goals whose code this one needs, or `none`. Always write it.

## Settle the questions first

A goal with open questions is saved as `draft`, and `/kairos:pursue-goal` refuses it. A loop does not settle an ambiguity, it repeats it. Answer, empty the section, and set `status: ready`.
