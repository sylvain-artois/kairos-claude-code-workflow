# Review contract

> What a reviewer receives, what it must answer, and what a flow does with the answer. To plug in your own, see [Change how code is reviewed](../how-to/customize-review.md).

## Input

The uncommitted changes of **one service**: staged, unstaged and untracked files together, restricted to the service's path. A change to several services gets one review each.

## Output

Findings in Markdown, under these exact headers. Leave out an empty section.

```markdown
## Critical
- `path/to/file.py:42` — {what is wrong, and why it blocks}

## High
- `path/to/file.ts:113` — {finding}

## Medium
- {finding}

## Low
- {finding}
```

| Level | Means | Story | Goal |
|---|---|---|---|
| Critical | data loss, a security hole, broken logic | stop and ask | one correction round, then an alarm |
| High | a serious bug risk, a broken contract | stop and ask | one correction round, then an alarm |
| Medium | should be fixed soon | reported | reported |
| Low | optional | reported | reported |

A reviewer that uses other words must be adapted before it reaches the gate. A report with no known header would read like a clean one.

## Choosing the reviewer

`review_command`, in the service's `spec.md`:

| Value | Reviewer |
|---|---|
| unset, or still `<TODO…>` | the default, `/kairos:review` |
| the name of a slash command | your command |
| the path of an executable | your script |
| `skip` | none. Tests and security still run |

### The default

`/kairos:review {path} --from {tree}` reads the diff once, in any language, and needs nothing installed. It reports only what it can defend, unless you raise `--effort`. Its instructions:

```
Review this diff. Emit findings grouped under `## Critical`, `## High`,
`## Medium`, `## Low` headers (omit empty sections). Focus on correctness,
security, and maintainability — not style. Be specific: cite file:line for
each finding. A finding is Critical/High only if it should block the commit.
```

### A slash command

It finds its own diff, or receives it inline, and must **answer in the same turn**. One that starts a background task returns before any review exists. Kairos refuses that answer: it runs the command again in the foreground, or asks. The built-in `/code-review` behaves this way, so it suits a person and not a gate.

### A script

The diff arrives on standard input, findings go to standard output, and nothing else is required:

- exit 0: no Critical, no High
- any other exit: something blocks

## How many times it runs

Once per service. If it finds something Critical or High, those findings are fixed, and it runs **one** more time with `--recheck`, which reports those two levels only. What is still there stops the run. A reviewer that does not know `--recheck` runs once.

Medium and Low findings are never fixed inside the gate. [Why](../explanation/gates.md#why-a-gate-runs-once).

## Deriving a severity

For a command that wraps a reviewer without severities, such as Claude Code's `code-review` findings:

| `category` | `verdict` | Level |
|---|---|---|
| `correctness`, with a scenario of lost data, leaked data, corrupted state or an exploitable hole | `CONFIRMED`, or absent | Critical |
| `correctness`, any other scenario | `CONFIRMED`, or absent | High |
| `correctness` | `PLAUSIBLE` | Medium |
| `test-coverage` | any | Medium |
| `simplification`, `efficiency`, other | any | Low |

An absent verdict means confident: it is absent when no verification pass ran.

## Security reports

The security gate is separate and has its own format. `/kairos:gate-security` answers as Anthropic's prompt does:

```markdown
# Vuln 1: xss: `foo.py:42`
* Severity: High
* Description: …
* Exploit Scenario: …
* Recommendation: …
```

`High` is its highest level: there is no Critical. `/kairos:gate-security-deep` uses the headers of this page, with a confidence and a `Fix:` field per finding. What each finding does is in [Security levels](security-levels.md#what-stops-a-run). A Medium there and a Medium in a code review are not the same claim.

When a security gate cannot run, nothing replaces it: a story asks, a goal raises an alarm.
