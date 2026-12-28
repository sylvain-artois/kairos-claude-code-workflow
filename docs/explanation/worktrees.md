# One session, one tree

> Kairos asks you to open a new Claude Code session inside a worktree. It will not move the one you have. Here is why.

## The failure this prevents

A review, a test command and an editor tool all look at the current directory. If a session starts in the main clone and works "over there" in a worktree, each of them has to be told where to look, every time. The day one is not, it reads the main clone, finds nothing wrong, and reports success on code it never saw.

That report looks exactly like a good one. We saw it happen: a test gate passed on a suite that had run against another checkout.

If the session is born in the tree, there is no wrong directory. Every tool, including those Kairos does not know about, reads the right code because there is no other code to read.

So `/kairos:worktree` prepares the tree, prints one line, and stops. You paste it in a second terminal.

## Why it runs from the main clone

Git allows a session to delete the tree it stands in. It succeeds, and every command after that fails, because the directory is gone. Creating a tree from inside another one computes its name and its memory from the wrong place. Doing both from the main clone removes the two problems at once.

## Why your files must be committed first

A worktree contains what git knows. A goal you wrote and did not commit is not there, and the run would fail later, for a reason that is hard to guess. The command checks while it is still cheap to fix.

The opposite holds for files git ignores: `.env` is needed and absent. Those are copied, because that is the only way they can arrive.

## Why memory is linked

Claude Code keeps its memory and history per directory. A new directory means an assistant that has forgotten your project. Kairos links the tree's memory to the main clone's, so the new session knows what the old one knew, and its transcripts stay with the project after the tree is gone.

## Why tests need care

Files are isolated by the tree. Containers are not. `docker exec api pytest` runs in a container started from the main clone, whatever directory you type it in. Kairos asks git which tree it is in and refuses such a command in a worktree. It does not look at `worktree_mode`, because a setting can be wrong about where you stand.

## What about running several at once

Two runs in two trees, in two terminals, do not see each other's files. They can still meet on a port, a database or a container name. Kairos runs your commands for that, `worktree_setup_command` and the two others, and does not choose ports: it cannot know what your stack needs.

Inside one run, goals and stories stay sequential. Each builds on the previous one, and Kairos cannot tell from the outside which would conflict.

## When not to bother

`worktree_mode: off` or `in_place` is simpler, and fine for one run at a time in a clone you are not using meanwhile. All the gates work the same.

To set it up: [Work in worktrees](../how-to/use-worktrees.md).
