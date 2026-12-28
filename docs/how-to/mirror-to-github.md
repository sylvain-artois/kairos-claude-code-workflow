# Mirror stories to GitHub issues

> Agents read the files, people read GitHub. PRDs become milestones and stories become issues, for teammates who own the domain and not the code.

It covers the story flow only: goals are not mirrored. It is off by default, and then no command touches the network.

## Turn it on

Install and authenticate `gh`, then run `/kairos:init` again. It asks once.

```markdown
- **issue_tracker**: github
- **issue_repo**: acme/data-platform
- **issue_body_mode**: summary
```

Set `issue_repo` yourself when the workspace holds several repositories: a wrong guess would open issues in someone else's project. Use `summary` when a non-developer reads the issues, `pointer` for a bare link to the file. Fields: [spec.md, Issue tracker](../reference/spec.md#issue-tracker).

If you already have a backlog, run `/kairos:sync-pm` once. It creates what is missing and writes the issue numbers back into the stories. Commit after it, because an epic refuses to start on uncommitted stories.

## What happens, and when

| You run | It does |
|---|---|
| `/kairos:create-prd` | Creates the milestone titled `{slug}` |
| `/kairos:create-story` | Creates one issue per story, labels it, files it under the milestone, writes `Issue: #N` back into the story file |
| `/kairos:implement-story` | Adds `status:in_progress` and assigns the issue to you |
| `/kairos:close-story` | Puts `Closes #N` in the PR body — GitHub closes the issue at merge. In `worktree_mode: off` there is no PR, so it closes the issue itself |
| `/kairos:implement-epic` | Aggregates every story's `Closes #N` into the epic PR |
| `/kairos:sync-pm` | Reconciles everything the above missed |

## Turn an issue into a story

```
/kairos:create-story --from-issue 57
```

This is the one way back. It reads the issue, writes the story, and links the two. An issue that already has a story is refused.

## Add to an issue without losing it

In `summary` mode, Kairos rewrites only what lies between `<!-- kairos:begin -->` and `<!-- kairos:end -->`. Write above or below. Keep the `<!-- kairos:STORY-042 -->` line: it finds the issue again after someone renames it.

## How stories and issues are matched

There is no table and no state file. The title carries the story id, the milestone title is the PRD's slug, and the story keeps its issue number.

| Kairos | GitHub |
|---|---|
| `prds/{slug}.md` | Milestone `{slug}` |
| `STORY-042` | Issue `STORY-042 — {Title}` |
| `Size`, `Priority`, impacted services | Labels `size:M`, `prio:P1`, `service:api` |
| `Status: in_progress` | Label `status:in_progress` |
| Story archived | Issue closed |

## When it fails

Nothing stops. If `gh` is missing or GitHub is down, you get a one-line warning, and `/kairos:sync-pm` catches up later. It never reopens an issue, never deletes one, and never creates a second one for the same story.

## What it does not do

- **It does not read edits back.** Content goes from files to GitHub. The file is what an agent reads at the commit it works from.
- **It does not drive GitHub Projects.** Add your issues to a board by hand.
