# How a goal run works

> Many short-lived agents, one script that keeps the score, and a judge who does not know what the others said. This page explains why.

## Three roles that do not trust each other

An agent asked whether its own work is finished tends to say yes. So a run separates the roles:

| Role | Does | Does not |
|---|---|---|
| **Generator** | writes the code of one round | commit, or decide the score |
| **Orchestrator** | cuts the work, runs `measure.sh`, commits | write any code |
| **Evaluator** | judges the final tree against the contract | fix anything, or see the generator's report |

The only score is the one the orchestrator measures. An agent that says "done" while a row is red gets another round. The evaluator reads the disk, not a summary, and audits the tests the generator wrote: a skipped test, or one that checks a constant, fails the row it claims to cover.

## Why rounds are short

Each time a model acts, it reads its whole conversation again. The cost of a round therefore grows with the square of its length, while a new agent starts cheap. Two short rounds cost less than one long one.

Hence the *lot*: two or three rows, all from one service. And hence the limit of about 60 tool calls. Written as advice, that limit was not kept, and measured rounds ran up to three times over. So the orchestrator now watches the count and stops a round that overruns. Little is lost, because the next agent starts from `STATE.md`.

`STATE.md` is what makes fresh agents possible. It records what works here, what was tried, and what leads nowhere, so that nobody discovers the project twice.

## Why the contract is locked

When a row stays red, the easiest way to turn it green is to change the row. So both files are hashed at the start, and any change stops the run, whoever made it. This also protects you from yourself: a remark made in the middle of a run is recorded as a ruling, not slipped into the contract. If you do decide to change a row, say so in answer to a question about it: the orchestrator makes the edit and [the row is worked on again](../reference/goals.md#signals-and-alarms).

A delegated run may correct a verifier that measures the wrong thing. It may never touch the sentence the verifier checks. A script compares each correction with the first version, so that small steps cannot add up to a different goal.

## Why three readers at once

Once the yardstick is green, the evaluator asks whether the contract holds, the review whether the code is sound, and the security gate whether it is safe. They used to run one after the other. A review finding then arrived after a green evaluation, changed the code, and made that evaluation worthless.

Now they read the same tree together, and their findings make one list. After the correction, only what moved is read again. We expect this to save a second evaluation; it has not been measured yet.

## Why nothing is committed until the end

The whole goal stays uncommitted until its gates pass. To the review it is one change, read as a whole and not in slices that each look fine. It also means that a run you abandon leaves nothing in your history.

## Signals and alarms

A loop needs to know what is fuel and what is fire. A red row or a review finding is a normal event: it feeds the next round. A changed contract, a file outside the declared services or an unsafe finding means the run is no longer doing what you approved. It stops and asks.

`autonomy: delegated` moves that line, but only for decisions that one later commit can undo. The [table](../reference/goals.md#autonomy) is fixed, and a brief cannot override it.

Limits alone make a timid orchestrator: a model given only rules follows them to the letter and stops at the first doubt. So a delegated chain is also given a mission, which is to deliver the series. It decides when the answer is clear, even on a choice that is costly to undo, and a needless stop counts as a failure.

## What a chain adds

Several goals share one tree and one branch, and each starts from the code the previous one committed. That is why goal B is measured at its turn and not at the start, and why a goal that fails stops the chain by default: the next one may stand on it.

One conversation drives the whole chain, and it grows. On a measured run of three goals it was close to a third of the total. This is the limit on how long a chain should be.
