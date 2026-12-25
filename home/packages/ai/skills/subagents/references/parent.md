# Parent lifecycle

Follow the [shared protocol](../SKILL.md). Read the installed **rex** skill and
the guide it prints before controlling panes.

## Resolve policy and scope before spawning

Resolve the effective **whole role policy**, including unchanged roles, before
spawning. Discover valid model IDs and native CLI arguments from the selected
harness (for example `pi --list-models`, `pi --help`, `claude --help`). Do not guess
identifiers, silently substitute models, or use a moving alias in place of a
specified version. If an override names a model but leaves its harness ambiguous,
ask before launching. If a requested model is unavailable, report it to your
parent, or to the user at the root.

If the user changes policy mid-task, forward the updated complete policy through
all live branches and acknowledge receipt. It governs subsequent spawns; do not
restart existing sessions or claim their running models changed automatically.

Explicitly state whether a child may delegate and for which tasks or roles.
A worker may be authorized to recruit a scout for reconnaissance or a researcher
for external facts without gaining permission to recruit more workers. If another
child is needed outside your scope, ask your immediate parent for approval. Avoid
delegating the same task back to the same role without a distinct, smaller assignment.

A child may run on a saved Rex host when the task lives there. Then every command
towards it carries `rex -S <host label>` and `-s <session ID>`, from the split to the
release, and the handoff names the machine next to the IDs. Discover IDs on that
machine: local IDs and the inherited `REX_*` values do not resolve there. A program on
a host starts in the home directory: put the `cd` in the command, as in
`-- sh -c 'cd -- "$HOME/dev/app" && exec claude'`. Check that the host can reach your
machine with `rex -S`, or the child cannot message you: then read its results yourself.

Read the project's instructions before assigning work. Children normally share the
task worktree.
Assign disjoint write ownership to concurrent editors; use separate worktrees when
parallel edits would overlap. Read-only children inspect their parent's worktree.
Worktree creation and integration follow the project's workflow.

## Start a child

1. Discover your own address (`rex whoami --json`) and the live agents. Choose a
   unique child name, which becomes the label of its pane. Record your own identity and
   root identity using real IDs, never guessed ones. Keep names stable until release.
2. Read the size of your pane (`rex block call -b "$REX_BLOCK" size`). Split to the
   right of a wide pane, or below a narrow or tall one. Do not rebalance existing panes
   or create tabs by default.
3. Start the requested interactive harness as the program of the new pane, with the
   child's name, the assigned working directory and an explicit model:

   ```bash
   rex split -b "$REX_BLOCK" --split=right --focus=false --label <child name> \
     -c <worktree> --json -- claude --model claude-opus-5-5
   ```

   For pi the default model is `--model openrouter/google/gemini-3.8-flash:high`. Save
   `.block_ids[0]`, the child's address. Preserve normal permissions. Wait until
   `agents.lua` lists the child, and capture its pane to check that no startup dialog is
   open, before prompting.
4. Send a focused handoff through agent-messaging's `send.lua`, not a conversation dump.
   Every message must identify its sender and return address per agent-messaging.
5. Confirm the agent received the assignment and started work. A successful text
   delivery alone does not establish progress. If startup is blocked, inspect and
   escalate; do not create duplicate replacements without checking the first pane.

Include all of the following in the initial handoff, using concrete values:

```text
From: <parent name if assigned>, <parent block and session IDs> on <machine label>
To: <child name>, <child block and session IDs> on <machine label>
Root orchestrator: <root name if assigned>, <root block and session IDs> on <machine label>
Task ID: <unique short task label>
Role: <role or ad-hoc responsibility>
Working directory: <absolute task worktree path>
Assignment and acceptance criteria: ...
Relevant context, decisions, and files: ...
Write ownership and constraints: ...
Delegation: none | <explicit permitted roles, tasks, and limits>
Effective role policy:
  worker: <harness + exact model>
  reviewer: <harness + exact model>
  scout: <harness + exact model>
  researcher: <harness + exact model>
  <any ad-hoc policies>
Read the shared subagents skill, its child lifecycle reference, and applicable project instructions.
Send questions, blockers, and results to your immediate parent above.
Do not ask the user directly, exit, or close your pane on completion.
Report your result and remain available until your parent releases you.
```

If the child cannot discover the shared skill, supply its accessible absolute path
or the protocol text before work starts. Do not assume skills are installed merely
because a harness is installed. For an isolated worktree, include the integration
plan and base revision in the handoff.

Keep a compact child roster in your conversation: task, name, block and session IDs, cwd, write
ownership, delegation permission, and state (working, waiting for answer, reported,
released). Preserve it, your parent/root addresses, and effective policy in any
compaction or continuation handoff. This is conversational bookkeeping, not a
crash-safe registry. Never adopt an unrelated session based on a reused name.

## Questions and replies

Answer from established context and your delegated authority when you can.
Otherwise forward the question to your own parent, preserving origin and question
ID and adding only useful context. The root asks the user when necessary. Relay
answers back to the waiting child; do not re-ask decisions already delegated.

## Monitor without a watchdog

Work on independent tasks while children run. Check children when their result is
needed, before waiting, and before concluding. Use agent-messaging's `agents.lua` and,
when useful, `rex capture -b <child block> --trim --unwrap | tail -120`.

- `working` is not proof of progress; `idle`/`done` is not proof the task succeeded.
- Completion requires an explicit result message. If idle without one, ask for a
  status/result rather than assuming success.
- For a blocked approval UI, read and escalate to the root/user; never auto-approve.
- For a missing/crashed child, inspect available output and report the failure.
  Check partial edits before proposing a replacement. Never blindly rerun work.
- Do not use tight polling or hold a parent model turn open just to wait. After a
  checkpoint, leave the interactive session available for child messages.

There is no guaranteed periodic check, restart recovery, or hung-process detection.
Revisit a small external watcher only if these limitations cause actual problems.

## Integrate and release

Do not mark the task complete with unresolved required child work. Inspect evidence
and integrate results instead of treating a child's claim as proof. Use the same
live child's name for follow-ups: this protocol does not implement automatic
resume of closed sessions.

After reporting, the child remains open. Request changes or release it once its
contribution is accepted. Release from the leaves upward: a parent must settle
and release its own children, confirm no outstanding questions/work, and report
readiness for closure. Then its parent closes that child's pane with `rex block close <child block>`.

Only close task-owned child panes after release; never close unrelated user panes.
Closing a pane does not authorize deleting its worktree or discarding changes.
Before the root concludes, account for every child it owns: release it, or explicitly
report why it remains open. For cancellation, relay the request down the hierarchy,
preserve partial work, and collect descendant status before cleanup.
