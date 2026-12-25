---
name: agent-messaging
disable-model-invocation: true
description: Discover and message existing agent sessions in Rex to coordinate work or report status. Use subagents instead when spawning and managing child agents.
---

# Messaging other agent sessions

Agents run in terminal panes of [Rex](https://www.superlogical.com/rex), which calls a
pane a block. Its server is the transport: it knows the state each agent reports, and it
can type into any pane. There is no separate message bus to set up.

For parent-child delegation, load the shared **subagents** skill as well. It defines
spawn handoffs, inherited model policy, question escalation, and result/release
messages. This skill remains the transport for those messages.

The three scripts are in [scripts](scripts), next to this file. Every shell call needs
the CLI on `PATH` first, because on `mbp` it is not there:

```bash
export PATH="${REX_BIN_DIR:-/usr/bin}:$PATH"
```

## Find the target

```bash
rex do scripts/agents.lua
```

One line per agent, tab-separated: block, session, agent (`claude-code`, `codex`, `pi`,
...), state (`idle`, `working`, `blocked`, `done`, `error`), working directory, and
title. The block and session IDs are the address. The title usually says what that
session is working on, which is the best way to pick the right one when several share a
directory.

An agent that has not reported a state yet is not listed: `rex block ls -s SESSION
--json` lists every pane.

Your own address, to tell the other agent where to reply, is the `block_id` and
`session_id` of `rex whoami --json`.

## Send

```bash
rex do -s SESSION scripts/send.lua block=BLOCK text="$message"
```

It pastes the text into that pane and presses Enter, exactly as if Samir had typed it.
Line breaks are kept. The message carries no sender identity, so **always say who you
are and where you are** in the message itself:

```text
From the Claude session in ~/dev/dotfiles (block:01a2..., session:01a2... on mbp): the
API schema is merged, you can regenerate the client.
```

Without that prefix the receiving agent has no way to tell a relayed message from
something Samir typed, and cannot reply to you.

Read the pane before sending, with `rex capture -s SESSION -b BLOCK --trim --unwrap |
tail -20`. The text goes to whatever runs there: do not send to a pane whose agent is
`blocked` on a dialog, whose agent has exited, or whose prompt holds a draft of Samir's,
because Enter would answer the dialog, run your message in a shell, or submit the draft.

## Delivery semantics

- **Target `idle`, `done` or `error`:** the message starts a turn at once, with no action
  from Samir.
- **Target `working`:** the agent's own prompt queues it. When it is read depends on the
  agent. Claude Code can read it between two tool calls, without waiting for the turn to
  end.
- **Target not running:** the message is lost, or reaches a shell. List the agents first
  rather than sending blind.

Messaging is one-way and fire-and-forget. The other session decides whether to reply;
do not block waiting for an answer unless Samir asked you to.

## Agents on another machine

`-S` sends any `rex` command to a saved host, scripts included. `rex hosts` lists them.

```bash
rex -S andromeda do scripts/agents.lua
rex -S andromeda do -s SESSION scripts/send.lua block=BLOCK text="$message"
```

IDs belong to one server: list the agents on the target and always pass `-s`, because
`$REX_BLOCK` is a pane of your machine. Say which machine you are on in the sender
prefix. A server knows only its own saved hosts: check that the receiver can reach yours
before asking it to reply with `-S`.

A connection error does not prove the message was not delivered: read the pane before
sending again.

## Optional: wait and read

`send.lua` prints the time of the agent's previous state. Pass it as `since`, or the wait
can end on the state from before your message:

```bash
since=$(rex do -s SESSION scripts/send.lua block=BLOCK text="$message")
rex do -s SESSION scripts/wait.lua block=BLOCK since="$since" seconds=600
rex capture -s SESSION -b BLOCK --trim --unwrap | tail -100
```

`wait.lua` prints the state in which the agent stopped, or `timeout`. If the agent was
already `working` when you sent, it can stop on the earlier turn: read what it answered.
`capture` prints the pane; for a full-screen agent, that is only what is on screen.

## When to use this

Use it when Samir asks to coordinate with, hand off to, or notify another session, or
when they ask what is running. Do not message other sessions unprompted: a message makes
another agent start working and spend tokens.
