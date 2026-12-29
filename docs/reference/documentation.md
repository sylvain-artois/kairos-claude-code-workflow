# Documentation

> How a service's documentation is updated after each delivery: fields, format, and what a replacement must do. To set it up, see [Document your services](../how-to/document-your-services.md).

`spec.md` holds configuration and an index. The documentation itself is in pages, one per domain of the service. After each source commit, the flow runs the service's `docs_command` and puts the result in the documentation commit.

## Fields

All in the service's `spec.md`, all optional.

| Field | Default | Meaning |
|---|---|---|
| `docs_command` | `/kairos:docs-update` when the spec has a `## Documentation` section | What updates the documentation after a commit |
| `docs_dir` | `{service path}/docs/reference` | Where the pages live, relative to the workspace root. Never the root itself |
| `docs_page_budget` | `20000` | Size a page aims for, in bytes. More than 10 % over, it should be split |

`docs_command` resolves the way `review_command` does:

| Value | What runs |
|---|---|
| unset, spec **with** a `## Documentation` section | `/kairos:docs-update` |
| unset, spec **without** one | the older behavior: `/kairos:spec-update` edits the sections inside `spec.md` |
| `/my-skill` | your own skill or slash command |
| anything else | a shell command: a script, a generator, a `claude -p …` |
| `skip` | nothing. The project documents itself another way |

## Page format

Plain Markdown, **reference** pages in the sense of [Diátaxis](https://diataxis.fr): they describe what is, and neither teach nor argue. Any site generator reads them (MkDocs, Docusaurus, Starlight), and so does a browser on your git host.

**What a page holds**

- One page per domain, never per goal or story.
- The present state only: no "since", no goal or story id, no decision date. History is in git.
- What a machine-readable source already says (OpenAPI, a database schema, `.env.example`) is linked, not copied. The page keeps what that source cannot say: what a row means, who writes it, what is never deleted.
- Internal names only when a reader needs them: an entry point, an error seen in a log. A short "Code" table at the end says which file holds what.

**In what order**

1. The title, then one or two plain sentences for someone who does not know this part.
2. How it works, in the order things happen. Numbered steps when it is a sequence.
3. The rules, by topic, each under a heading that names the topic.
4. Then endpoints, commands, data, settings, limits, code: only the sections that apply.

**How it reads**

- Short sentences, one idea each. A term is defined where it first appears.
- A table is for things that share the same fields, with short cells: aim under 150 characters, never over 300. Longer text goes under its own heading. A JSON answer becomes a small table of fields and meanings.
- `**WHEN** … **THEN** …` only where a condition decides the outcome, in one or two sentences.
- No line over 600 bytes. `/kairos:spec` reports the longer ones as `LONG-LINES`.

**What is never dropped for the sake of length**: a route with its rights, inputs and errors; a command with its options and exit codes; a variable; a threshold; a security or privacy rule; a known limit; a reason or a warning someone wrote by hand.

Tutorials, how-to guides and explanations are yours to write. They cannot be derived from a diff.

See an [example page](../examples/docs-page-example.md). The index follows the link-list form of [llms.txt](https://llmstxt.org): a link, a colon, what the page answers.

## Replacing the default

A replacement gets the same information and has the same duties as the default. A slash command receives the same arguments:

```
/my-skill {service} --from {tree} --unit {STORY-NNN | goal-slug} --since {sha}
```

A shell command runs from the root of the tree and reads the environment. Nothing is substituted into the command line, so no title or free text ever reaches a shell:

| Variable | Value |
|---|---|
| `KAIROS_WORK` | absolute path of the tree |
| `KAIROS_SERVICE`, `KAIROS_SERVICE_PATH` | the service, and its path |
| `KAIROS_DOCS_DIR` | its `docs_dir`, relative to the tree |
| `KAIROS_SINCE` | the source commit |
| `KAIROS_UNIT`, `KAIROS_UNIT_FILE` | `STORY-042` or `goal-checkout`, and the path of its file |

```markdown
- **docs_command**: pnpm --filter api docs:generate
- **docs_dir**: api/docs/generated
```

Its duties:

- **Write only under `docs_dir`**, plus the service's `spec.md` for the index. Kairos checks the changed paths on disk afterwards; anything else is a stop.
- **Do not commit.** The flow does, with the archive.
- **Exit non-zero on failure.** A failed documentation step is reported, and stops a story's close or a goal's finalization on a question. The source commit already made is kept.
- **Need nobody.** Add an `allow` rule: an unattended run cannot answer a prompt ([permissions.md](permissions.md)).

The gate reads `docs_dir` from the last commit, so changing it takes effect one commit later.

Under the armed commit gate (`enforce`), the documentation commit is exempt only when it holds Markdown under `docs_dir`, `spec.md` files and project management. A generator that writes JSON or HTML there needs an `--override` for that commit ([gate-receipts.md](gate-receipts.md)).
