# Change how code is reviewed

> Each service chooses its reviewer with `review_command`. Leave it out and `/kairos:review` does the work, in any language.

## Try the default on your changes

```
/kairos:review api/
```

It reports and changes nothing. `--effort high` also reports what it could not confirm.

## Teach it your conventions

Write a slash command in `.claude/commands/review-api.md` that knows your framework, and name it:

```markdown
- **review_command**: review-api
```

Start from the [example](../examples/review-command-example.md). It must answer in the same turn. A command that hands the work to a background task returns nothing the gate can read.

## Use a tool you already have

```markdown
- **review_command**: scripts/review.sh
```

The script gets the diff on standard input, prints its findings, and exits non-zero when something must block. The [review contract](../reference/review-contract.md) gives the exact format.

## Go deeper with the default

To change only the depth, write a one-line command that calls `/kairos:review api/ --effort high`.

## Turn it off for a service

```markdown
- **review_command**: skip
```

Tests and the security review still run. If a run makes this change itself, it counts as weakening a gate and raises an alarm.

## Add a security review

That is a separate gate: set `security_review: true` and choose a [level](../reference/security-levels.md).
