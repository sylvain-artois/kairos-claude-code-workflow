# Work with stories

> You trace the path: a PRD, a list of stories, acceptance criteria. Use it when the path matters, when a teammate follows the backlog, or when the work is best cut up front. Otherwise, [write a goal](write-a-goal.md).

## From an idea to a pull request

```
/kairos:create-prd "let users export a report as CSV"
/kairos:create-story                     # proposes a cut, writes after you approve
/kairos:implement-story STORY-001        # writes the code: no tests, no commit
/kairos:close-story STORY-001            # tests, QA, review, security, commit, docs, archive, push
```

Look at the diff between the last two whenever you like. `close-story` stops and asks on a red test or on a Critical or High finding, and commits nothing until it is settled.

If only the finish line of a PRD turns out to matter, make it a goal: `/kairos:create-goal --from-prd {file}`.

## Run several stories

```
/kairos:implement-epic {epic}                          # every open story of a PRD
/kairos:implement-epic STORY-012..STORY-014            # part of it
/kairos:implement-wave {name} STORY-002 STORY-005      # an explicit list, across PRDs
```

Either way: one branch, one pull request. Stories run in dependency order, each with one agent that writes and another that checks and commits. A partial epic is fine: it stays on its branch, and the pull request opens when the last story closes. [Three or four stories per run](keep-runs-cheap.md) is a good size.

Under `worktree_mode: epic_shared`, open the tree first with `/kairos:worktree {epic}`, or `{name} --wave` ([guide](use-worktrees.md)).

## Order them

Write `Depends on: STORY-041` in the story that needs the other, never the reverse. A story does not start while its dependency is open. [Stories and PRDs](../reference/stories.md) has all the fields.

## Check behavior before a human does

A test plan is a list of steps with visible results, kept next to the service:

```
/kairos:create-test-plan api "smoke test for invoice export"
/kairos:qa api
```

`close-story` runs a service's plans each time the service is touched. See an [example plan](../examples/test-plan-lite-example.md).

## Share the backlog

[Mirror stories to GitHub issues](mirror-to-github.md) when someone on the team does not work in the repository.
