# Why gates leave proof

> A review that found nothing and a review that never ran produce the same text. Most of the machinery around gates exists to tell them apart.

## The false green

"Security review: clean." An agent can write that sentence after reading every line, after reading the wrong directory, or after reading nothing. It is rarely a lie. The agent called something, got an empty answer back, and summed it up in good faith.

We have met each form of it on real runs: a gate that read an empty diff, one that tested another checkout, one that answered in a single step with a perfect report and no work behind it. Telling the agent more firmly does not help, because nothing shows when it did not listen.

So Kairos does not ask an agent whether a gate ran. It looks for a trace that only running the gate can leave.

## Three traces

- **A token.** The script that collects the diff prints a random token at its head. A receipt cannot say "passed" without it, so a gate that never held the diff cannot be recorded as green.
- **A verdict on disk.** A gate that finds nothing records it, tied to a fingerprint of the code it read. The caller believes the record and not the reply.
- **A receipt.** It ties the result to the exact content. Change a file afterwards and the receipt no longer matches. That is intended: nobody has reviewed the new version.

**What this does not prove.** A model determined to cheat could copy the token without reading. A passed review is still one reading by one model, which can miss a bug. These traces remove the accidents we measured, not bad faith and not error.

## Why each gate has its own agent

The agent that wrote the code is the worst placed to review it. It knows what it meant, and reads that instead of what it wrote. A gate starts in a fresh context, with the diff and nothing else.

## Why a gate runs once

It is tempting to review until the review is clean. It does not converge. A reviewer reads the new diff afresh each time and finds a different set of remarks. On one measured story, seven passes gave 7, 8, 8, 4, 6, 3 and 5 findings, and reviews came to about half the cost of the run.

Hence one pass, one correction of what truly blocks, one recheck. The rest is listed for you.

## Two security readers

The first security reader uses Anthropic's review prompt word for word. It is tuned to stay quiet: it reports only what it is sure of, and never mentions vulnerable dependencies, rate limits, missing hardening or prompt injection. For an ordinary change, that restraint is right.

It also means that asking for "more findings" changes nothing, since the others were never written. A higher [security level](../reference/security-levels.md) therefore adds a second reader with a different brief, and leaves the first one alone.

Security also runs twice in time. Before the commit, Kairos reads the pending changes, which Claude Code's built-in review cannot see because it compares commits. Before the push, the built-in review reads the whole branch, which shows what no single change does.

## Why Kairos observes by default

A gate that blocks with no way out gets disabled the first time it is wrong, and then there is no gate. So the commit hook only logs until you arm it, any refusal can be overridden with a reason that stays on record, and a push is never refused. If you have read the warning and push again, you have decided. A visible exception is fine. A silent one is the problem.

How to use them: [Gate receipts](../reference/gate-receipts.md). The rules a reviewer follows: [Review contract](../reference/review-contract.md).
