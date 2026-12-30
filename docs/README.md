# Kairos documentation

> Start with a goal: say what must be true when the work is done, and let agents find the way there. Use stories when the way matters too.

**New here?** Follow [Your first goal](tutorials/first-goal.md), about half an hour of your attention and one run.

## Tutorial

- [Your first goal](tutorials/first-goal.md): from an empty `spec.md` to a pull request, on a project you already have

## How-to guides

Goals:

- [Write a goal that converges](how-to/write-a-goal.md): assertions, verifiers, invariants, size, and the mistakes that stall a run
- [Run goals](how-to/run-goals.md): one goal, a chain, answering an alarm, resuming
- [Leave a run alone overnight](how-to/run-unattended.md): `autonomy: delegated`, permissions, what to read in the morning

Your project:

- [Set up a project](how-to/set-up-a-project.md): `/kairos:init` on existing code, several services or several repositories
- [Work in worktrees](how-to/use-worktrees.md): one tree per run, isolated tests, one stack per tree
- [Document your services](how-to/document-your-services.md): pages and index, splitting an old `spec.md`, plugging in your own tool
- [Keep a roadmap in step](how-to/keep-a-roadmap.md): `pm_derive_command`, with a script to start from
- [Change how code is reviewed](how-to/customize-review.md): your own reviewer, a script, or none
- [Keep runs cheap](how-to/keep-runs-cheap.md): what makes a run expensive, and what to do about it

Stories:

- [Work with stories](how-to/work-with-stories.md): PRD, stories, epics, waves, test plans
- [Mirror stories to GitHub issues](how-to/mirror-to-github.md): for teammates who do not read the repository

## Reference

- [Commands](reference/commands.md): every command, its arguments, what it writes
- [spec.md](reference/spec.md): every configuration field
- [Goals](reference/goals.md): `GOAL.md`, `measure.sh`, run files, statuses, signals and alarms, autonomy
- [Stories and PRDs](reference/stories.md): fields, files, dependencies
- [Documentation](reference/documentation.md): `docs_command`, the index, the page format
- [Security levels](reference/security-levels.md): what each level looks for, and what stops a run
- [Review contract](reference/review-contract.md): what a reviewer receives and must answer
- [Permissions](reference/permissions.md): the rules your project must grant
- [Gate receipts](reference/gate-receipts.md): the proof a gate ran, the commit hook, the log
- [Examples](examples/): filled-in specs, a goal, a documentation page, a test plan, a review command

## Explanation

- [Goals and stories](explanation/goals-and-stories.md): why the goal is the default, and when it is not
- [How a goal run works](explanation/goal-runs.md): lots, fresh agents, the lock, the parallel readers
- [One session, one tree](explanation/worktrees.md): why Kairos never moves a running session
- [Why gates leave proof](explanation/gates.md): false greens, and what each mechanism does and does not prove

## The project

- [Internals](internals.md): how the plugin is built, for contributors and the curious
- [Need help](need-help.md): what does not work as we want yet, and where you can help
