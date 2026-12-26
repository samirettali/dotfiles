---
name: rex
description: Use the rex CLI to manage Rex sessions, open tabs, arrange panes, run visible long-lived commands, inspect terminal output, and control connected Rex apps. Use agent-messaging to communicate with agents.
---

# Rex

Rex is the terminal and multiplexer Samir uses. Its server keeps the sessions, on
`mbp`, `andromeda` and `vega`.

## Read the official guide first

The installed CLI prints its own guide, and that guide is the authority on syntax:

```sh
export PATH="${REX_BIN_DIR:-/usr/bin}:$PATH"
rex __internal skill --feature-session-naming=false
```

Read it before running anything. Do not take command syntax from memory or from this
file. If the command fails, start with `rex whoami --json`, then `rex --help`. The rest
of this file is only what the guide does not say.

## What bites

- On `mbp` the `rex` on `PATH` can be older than the running server, whose own CLI is
  in `REX_BIN_DIR`. Run the `export` above in every shell call that uses `rex`,
  because your shell calls do not share variables.
- `rex` starts a missing local server by itself. Pass `--autostart=false` in anything
  that only looks.
- With `-S HOST`, always pass `-s SESSION`: `$REX_BLOCK` is a pane of this machine.
- Client actions (`rex -C CLIENT do ...`, `rex open`) need Remote Control, which Samir
  turned on. `rex focus` moves only the server's active tab, and the app keeps its own.

## When not to use a pane

For a process Samir does not need to watch, your own background execution is simpler
than a pane, and it survives across turns just as well. Use a pane when the output is
worth seeing, or when the process must outlive the agent session.

## Housekeeping

Do not close what you did not create. Close the panes you did create, once the process
is done. Open them with `--focus=false`: Samir may be typing in another one.

## Related

**agent-messaging** lists the agents of a server and sends them messages.
