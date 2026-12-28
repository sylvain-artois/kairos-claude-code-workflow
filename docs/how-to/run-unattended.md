# Leave a run alone overnight

> Three things stop a run nobody is watching: a permission prompt, a question, and a bad yardstick. Deal with them before you leave.

## 1. Grant the permissions

Agents cannot answer a prompt. A missing rule looks like a failing gate. In `.claude/settings.json`, allow at least the test command, whatever `measure.sh` calls, and the commands named in your specs. [Permissions](../reference/permissions.md) lists them with examples.

## 2. Try the first round while you are there

The yardstick is locked once the run starts. Most lost nights come from a row that no code could turn green. Read the first measure ([what to look for](write-a-goal.md#read-the-first-measure-closely)), then stay for round one.

## 3. Say how much it may decide

By default a run stops on anything the contract does not settle. To let it take the decisions that can be undone:

```
/kairos:pursue-goals reports report-engine report-list report-detail autonomy:delegated -- Prefer boring solutions. Do not touch the pricing page.
```

The text after `--` is your brief. Every agent of the run receives it word for word. To make this the default, put `- **autonomy**: delegated` in the root `spec.md`.

A delegated run may add up to three rounds when the score still rises, change approach once, correct a verifier that measures the wrong thing, and pick the most reversible option on a product detail. It still stops for a weakened assertion, a security finding with no clear fix, a costly architecture choice, or work outside the declared services. The [exact table](../reference/goals.md#autonomy) is in the reference.

Declare `depends_on` in each goal, `none` included. When a goal will not converge, a delegated chain sets it aside and goes on with the goals that do not need it. A goal that does not say is skipped.

## 4. Choose how it ends

`push_mode: auto` pushes the branch at the end. `manual` stops at the push and waits for you, which is the safe choice if your SSH key has a passphrase. Nothing is ever merged for you.

## In the morning

Read in this order:

1. **The end of the conversation**: a question, or the summary.
2. **Amendments**, if any: `AMENDMENTS.md` shows each corrected verifier, before and after, with its proof.
3. **`For the human`** in each `STATE.md`: every choice taken for you, and how to undo it.
4. **`RUN.md`**: one line per round.

Goals that were set aside are listed with the command that resumes them. To see them at any time:

```bash
git for-each-ref refs/kairos/parked
```

They live in your clone only. A push does not send them.
