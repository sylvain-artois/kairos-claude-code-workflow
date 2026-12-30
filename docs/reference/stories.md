# Stories and PRDs

> Fields and files of the story flow, and the dependency graph they form. To use it, see [Work with stories](../how-to/work-with-stories.md).

## Files

| Path under `project_management_dir` | Written by |
|---|---|
| `prds/{slug}.md` | `/kairos:create-prd` |
| `stories/STORY-{NNN}-{slug}.md` | `/kairos:create-story` |
| `done/` | `/kairos:close-story` moves stories there, and a PRD once no open story needs it |
| `ROADMAP.md` | `/kairos:create-story` adds rows, `/kairos:close-story` moves them to *Done* |

Numbers have three digits and never repeat, archive included.

## PRD fields

| Field | Values |
|---|---|
| `project`, `created` | |
| `status` | `draft` |
| `depends_on` | slugs of the PRDs this one needs |
| `serves` | your own requirement ids |

Sections: Problem Statement, Target User, Proposed Solution, Success Metrics, Scope, Dependencies, Open Questions.

## Story fields

| Field | Values | Used for |
|---|---|---|
| `Status` | `backlog`, `in_progress`, `done` | Choosing and closing |
| `Size` | `S` under 2 h, `M` 2 to 8 h, `L` 1 to 2 days | Your planning |
| `Priority` | `P0`, `P1`, `P2` | Choosing the next one |
| `Depends on` | story ids | A story does not start while one is open. Epics and waves sort on it |
| `Source PRD` | a path | Archiving the PRD |
| `Epic` | the PRD's file name, without `.md` | Grouping |
| `Branch` | a branch | Rewritten when the story closes |
| `Serves` | your own requirement ids | Traceability |
| `Issue` | `#57` | The [GitHub mirror](../how-to/mirror-to-github.md) |
| `Created` | a date | |

Sections: Objective, Existing References, Context, Acceptance Criteria, Impacted Services, Technical Notes, Out of Scope, QA Checklist. *Impacted Services* sets which gates run, and the files a story may touch.

A field that is empty, absent, or `—` means "none".

## Dependencies

An edge is written once, on the side that **needs** the other. "Who is waiting for me" is never stored: compute it by reversing the edges.

| | Goal `depends_on` | PRD `depends_on` | Story `Depends on` |
|---|---|---|---|
| Holds | goal slugs, or `none` | PRD slugs | story ids |
| Effect | the goal is refused until they are done | none, it is for planning | the story does not start |

An id resolves to an open file, or to one under `done/`, which means satisfied. If it resolves to neither, the graph is broken: report it, never drop it.

- A story that depends on a story of another PRD implies an edge between the two PRDs. `/kairos:create-story` warns when it is missing, and does not add it.
- Two stories that touch the same service are not dependent for that reason.
- Anything that is not a slug, such as a vendor or a migration, goes in the PRD's *Dependencies* section, as prose.

To read the whole graph:

```bash
PM=project-management
grep -H -m1 -E '^- \*\*depends_on\*\*:' "$PM"/goals/*/GOAL.md "$PM"/goals/done/*/GOAL.md "$PM"/prds/*.md 2>/dev/null
grep -H -E '^- \*\*(Depends on|Epic|Size|Status)\*\*:' "$PM"/stories/*.md "$PM"/done/STORY-*.md 2>/dev/null
```

From it a planning tool can derive the order, what can run in parallel, the critical path, progress, and which item blocks the most others. Kairos stores no date and draws no chart.

## Serves

Ids from **your** vocabulary: requirements, OKRs, compliance controls. Goals carry the same field. Kairos never resolves, checks or sorts on them, and an unknown id is not an error.

A requirement is done when everything that serves it is done, archive included. Compute that with a script, and let [`pm_derive_command`](../how-to/keep-a-roadmap.md) run it.
