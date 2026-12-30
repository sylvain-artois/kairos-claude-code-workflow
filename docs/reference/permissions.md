# Permissions

> Kairos grants itself nothing. These are the rules your project adds, so that agents nobody is watching are not stopped by a prompt.

The agents of a run cannot answer a question. A command that needs approval is a command that does not run, and it reads like a failing gate.

## Where to write them

| File | Shared | Use it for |
|---|---|---|
| `.claude/settings.json` | yes, versioned | anything a run needs. Everyone inherits it |
| `.claude/settings.local.json` | no | your machine only |

Claude Code writes to the local file when you approve a prompt. `/kairos:worktree` copies that file into each new tree, but not to your teammates.

## What to allow

| Needed by | Rule for | Example |
|---|---|---|
| every run | the test command of each service, and `worktree_test_command` | `Bash(pytest *)` |
| goals | the yardstick, and what its rows call | `Bash(sh project-management/goals/*)`, `Bash(curl *)` |
| `pm_derive_command` | that command | `Bash(make roadmap)` |
| `docs_command`, `security_command` | those commands, if you declare them | `Bash(pnpm --filter api docs:generate)` |
| `push_mode: auto` | the push | `Bash(git push -u origin *)` |
| anything rendered | the browser, below | |

Write the rule for the command you declared, not for these examples. A bare command matches an exact rule, which is the tightest there is. A compound one needs a wildcard, so keep declared commands short and put the complexity in a script.

## The test command

The one most often missing. A `worktree_test_command` sets variables and builds a container, which is what a permission check is most likely to stop:

```json
{ "permissions": { "allow": ["Bash(cd */api && CONTAINER_ENV_PREFIX=* docker compose *)"] } }
```

## The browser

The evaluator, the story closer and `/kairos:qa` can drive a browser through a Playwright MCP server that you install. The agents that write code have none, on purpose.

```json
{
  "permissions": {
    "allow": [
      "mcp__playwright__browser_navigate",
      "mcp__playwright__browser_navigate_back",
      "mcp__playwright__browser_snapshot",
      "mcp__playwright__browser_take_screenshot",
      "mcp__playwright__browser_console_messages",
      "mcp__playwright__browser_network_requests",
      "mcp__playwright__browser_evaluate",
      "mcp__playwright__browser_click",
      "mcp__playwright__browser_type",
      "mcp__playwright__browser_fill_form",
      "mcp__playwright__browser_select_option",
      "mcp__playwright__browser_press_key",
      "mcp__playwright__browser_file_upload",
      "mcp__playwright__browser_wait_for",
      "mcp__playwright__browser_handle_dialog",
      "mcp__playwright__browser_tabs",
      "mcp__playwright__browser_resize",
      "mcp__playwright__browser_close"
    ],
    "additionalDirectories": ["~/.cache/ms-playwright"]
  }
}
```

`additionalDirectories` lets agents read the screenshots, which are written outside your repository. Use the directory your server writes to. The tool that runs arbitrary code in the page is left out on purpose.

Without a browser nothing fails: the check is reported as not run, and a `ui` step of a test plan as `SKIPPED (no browser)`.

## Check it

Run something small unattended and read the summary. `BLOCKED` with a permission message is a missing rule, not a broken project.
