# Work in worktrees

> A worktree is a second checkout of your repository. A run gets its own, so your main clone stays free and nothing it does can disturb it.

Why Kairos asks you to open a new session for it: [One session, one tree](../explanation/worktrees.md).

## Turn it on

In the root `spec.md`:

```markdown
- **worktree_mode**: epic_shared
- **worktree_prefix**: acme
```

`epic_shared` means one tree and one branch per run. The name comes from epics; goals use it the same way. For a single run without a tree, add `worktree_mode:in_place` or `worktree_mode:off` to the command.

## Run a goal in its own tree

1. Commit the goal. A worktree only carries committed files.
2. From the **main clone**:
   ```
   /kairos:worktree {slug} --goal
   ```
   For a chain, give the run a name and list the goals: `/kairos:worktree reports --goal report-engine report-list`.
3. Paste the line it prints into a **second terminal**. It opens Claude Code in the tree and starts the run.
4. After the push, from the main clone:
   ```
   /kairos:worktree {slug} --goal --teardown
   ```

The command refuses a goal that is not committed, copies the ignored files the tree needs, and links Claude Code's memory so the new session knows what the old one knew. Run it again on the same name to join the tree instead of creating it.

For stories: `/kairos:worktree {epic}`, or `{name} --wave`. For anything else: `{name} --raw`.

## Bring the files git ignores

A new tree has no `.env`. Declare such files in the service's `spec.md`:

```markdown
- **worktree_seed_files**:
  - api/.env
```

They are copied each time you create or join the tree. `.claude/settings.local.json` and the ignored files a goal quotes in backticks are copied without being declared.

## Make the tests read the right code

`docker exec api pytest` tests the code the container was started from, which is your main clone and not the worktree. Kairos detects this and blocks the test gate. Give it a command that builds from the tree:

```markdown
- **worktree_test_command**: cd {worktree}/api && CONTAINER_ENV_PREFIX={worktree_id}- docker compose -p {worktree_id} run --rm --build api pytest tests/ -v
```

`run --rm` publishes no port, so it cannot clash with the live service. The prefix gives the image and the container their own names, provided the Compose file uses it. Prepare it once, from the main clone:

```
/kairos:setup-worktree-isolation
```

It adds `${CONTAINER_ENV_PREFIX}` to the names in your Compose files. Without the variable, nothing changes. Review the diff and commit it.

A test command that does not attach to a container needs none of this.

Then [allow the command](../reference/permissions.md#the-test-command): it is long, sets variables and builds a container, so it is the first thing a permission check stops.

## Give each tree its own stack

A goal that probes the running app needs an app that runs **its** code. If your project can serve a second copy on other ports, declare three commands in the root spec:

```markdown
- **worktree_setup_command**: scripts/stack-per-tree.sh up {worktree}
- **worktree_env_command**: scripts/stack-per-tree.sh env {worktree}
- **worktree_teardown_command**: scripts/stack-per-tree.sh down {worktree}
```

`env` prints the addresses, one per line:

```sh
export MEASURE_BASE_URL=http://localhost:4331
export MEASURE_API_URL=http://localhost:8111
```

The line you paste loads them, so `measure.sh` reaches this tree's app. It works only if the goal names its addresses through variables, which `create-goal` does. Kairos never picks a port. `up` must be safe to run twice: it runs again each time you join the tree.

## When something goes wrong

| You see | Do |
|---|---|
| "runs **inside** the goal's worktree" | You are in the main clone. Use the printed line in a second terminal |
| "`{pm}/` has uncommitted changes" | Commit your goals and stories, then run it again |
| Tests gate `BLOCKED`, fixed container | Declare `worktree_test_command` |
| Memory "not linked" | A session already ran there. Move the directory it names aside, then join again |
| Setup command failed | The tree exists. Fix the command and run `/kairos:worktree` again |
| Teardown refuses | The tree holds uncommitted work, or commits you did not push. Look before you decide |

All names and fields: [spec.md, Worktree](../reference/spec.md#worktree).
