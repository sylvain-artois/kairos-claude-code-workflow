# Document your services

> Kairos updates the documentation after each delivery, from the diff. Pages describe what a service does today, and `spec.md` lists them.

## Start on a new service

`/kairos:init` leaves an empty index in the service's `spec.md`. That is enough: from then on, each goal or story writes the pages its changes call for. To document what already exists:

```
/kairos:spec {service} backfill
```

It reads the code, writes pages, marks what it could not confirm with `<TODO>`, and shows you the diff. It commits nothing.

## Move an old `spec.md` into pages

A service whose documentation still sits inside `spec.md` keeps working as before, but the file grows with every delivery. To split it:

1. Wait until no other branch is editing that file.
2. Run `/kairos:spec {service} split`, and agree on the list of pages it proposes. Take your time here: page names are costly to change later.
3. Look for `ok: n line(s) accounted for`. The text is moved word for word, and a script checks that no line is missing.
4. Commit the move on its own.
5. Rewrite the pages: `/kairos:spec {service} compact all`. It rewrites one page first and waits for you to approve the format, then does the others.

Do not stop at step 4. A split only moves text: if the old file was hard to read, so are its pages. The rewrite also reads the code, so expect a list of places where the old text was wrong. For a single page, use `compact {page}`.

## Write an index that helps

Agents read the index, then open one page. The description decides whether it is the right one:

```markdown
## Documentation

- [Crawl](docs/reference/crawl.md): read outcomes, robots rules, queues, retry policy
```

List what the page answers, in words someone would search for. "Everything about crawling" helps nobody.

## Keep the documentation you already have

If it is written by hand, link to it from the index. If a tool builds it, let Kairos call the tool:

```markdown
- **docs_command**: pnpm --filter api docs:generate
- **docs_dir**: api/docs/generated
```

If Kairos should not touch it at all:

```markdown
- **docs_command**: skip
```

## Use your own skill

Set `docs_command: /my-docs`. It receives the same arguments as the default one and must follow a few rules: write only under `docs_dir`, do not commit, fail loudly. The [documentation reference](../reference/documentation.md#replacing-the-default) lists them.

## Check the state of things

```
/kairos:spec
```

Without a service, it audits all of them: sizes, lines too long to read, dead links, pages missing from the index. It changes nothing.

## Add what a diff cannot say

Kairos writes *reference* pages: what exists, and how it behaves. Tutorials, guides and the reasons behind a design are yours to write. Put them next to the pages and add them to the index. The updater corrects a page a change makes untrue, and leaves the text it cannot explain from the code.
