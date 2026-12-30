# Set up a project

> `/kairos:init` reads an existing project and writes its `spec.md` files. It never edits a file it did not create.

Run it from the workspace root: your repository, or the folder that holds several repositories.

```
/kairos:init
```

It detects services, test and lint commands, the git host, the default branch and a changelog, shows them, and asks before writing. Run it again whenever you add a service: it shows a diff and keeps what you wrote.

## Check these fields

In the root `spec.md`:

| Field | Start with | Change it when |
|---|---|---|
| `push_mode` | `manual`: Kairos prints the push command | your shell can push without a passphrase → `auto` |
| `worktree_mode` | `off`: work in the current tree | you want a branch per run → `in_place`; a separate tree per run → `epic_shared` ([guide](use-worktrees.md)) |
| `autonomy` | absent: a run asks when in doubt | you leave runs alone → `delegated` ([guide](run-unattended.md)) |

In each service's `spec.md`, `test_command` must work when pasted from the workspace root. All fields: [spec.md reference](../reference/spec.md).

## If you have several repositories

Run Kairos from the parent folder, and put `spec.md` there. Each service is one repository. See the [multi-repository example](../examples/spec-root-multirepo.md).

## If your layout is unusual

Services declared in `turbo.json`, a `Procfile` or Bazel are not detected. `/kairos:init` asks you for the list.

## If you already have documentation

Leave it where it is. Point the service's index at it, or name the tool that builds it: [Document your services](document-your-services.md).

## If you have a folder of stories or tickets already

`/kairos:init` stops and offers to use it as `project_management_dir`. It never moves your files.

## Turn on what you need

- A security review for a sensitive service: `security_review: true`, then a [level](../reference/security-levels.md).
- Your own reviewer: [Change how code is reviewed](customize-review.md).
- A generated roadmap: [Keep a roadmap in step](keep-a-roadmap.md).
- Issues for teammates: [Mirror stories to GitHub](mirror-to-github.md).

## Update Kairos

```
/plugin marketplace update kairos
/plugin update kairos@kairos
```

Then restart Claude Code. Hooks load when a session starts.
