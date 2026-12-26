# Rex

Read this before changing the Rex configuration, its agent hooks, or its Neovim integration.

## Installation

- On `mbp` the app comes from the NUR package, which follows the preview feed, and `home/mac/rex.nix` turns off its own updates. A copy in `/Applications` would have the same bundle ID, and `open -a Rex` could start either.
- The app runs its server from `~/Library/Application Support/com.superlogical.rex/RexServer`, outside the bundle, under launchd. The server keeps the sessions, so replacing or restarting the app does not end them.
- On `andromeda` and `vega` the `rex` Ansible role of the `servers` repository installs it from Superlogical's apt repository. The login server listens on the tailnet, port 7297.
- `home/mac/rex.nix` writes `~/.config/rex/init.lua`, and a switch that changes it reloads the running server's config. `home/linux-shell.nix` adds the terminfo entry.

On `mbp`, `rex` on `PATH` is the CLI inside the app, which can be older than the running server: use `$REX_BIN_DIR/rex` in a Rex terminal.
`rex -S HOST` runs any command against a saved host.

## Settings

Rex reads its settings window from the `com.superlogical.rex` preferences, not from `init.lua`: there, `rex.set` accepts only resume rules. `home/mac/rex.nix` writes both.

- To try a setting, change it in the app. It lasts until the next switch, which puts back every value `rex.nix` declares. To keep it, copy its new value to `rex.nix` first.
- Read a value with `defaults read com.superlogical.rex KEY`. The same preferences hold window positions and the text of past notifications, so do not dump them whole.
- `rex-themes.py` writes the custom themes, all in one preference.
- Remote Control is not declared, so that Samir turns it on by hand.

## Agents

Claude Code, Codex, pi and agy report their state to Rex by themselves, with an escape sequence. `docs/sketchybar.md` covers how the bar reads it.

`rex skill setup` installs a SessionStart hook and a skill by editing each agent's files, which are store links here. Nix writes the same things:

| Agent | Hook | Where |
| --- | --- | --- |
| Claude Code | SessionStart | `claude-code.nix` |
| Codex | SessionStart | `codex.nix`, `hooks.json` and the trust entries in `config.toml` |
| pi | none: Rex has no hook for it | |

The hook tells the agent which terminal it runs in. For Claude Code it also lets Rex resume the session after a server restart; pi reports its own resume command.

`codex.nix` computes the hash with which Codex trusts each hook, from the hook itself. If Codex changes how it computes it, it asks to trust the hook at the first start after a switch.

### Codex after a server restart

Codex can report its resume command to Rex, but it refuses to when the session can write to the whole disk (`allows_installation` in its `terminal_resume.rs`), and it hides the token from its hooks. A sandbox would lift that, and it would also stop `ps`, `sudo` and headless Chromium, which agents need to test what they build. On vega the sandbox does not start at all.

So `codex.nix` keeps full access and records the session itself, in `~/.local/state/rex/codex/<block>`:

- The `codex` wrapper writes the session named on the command line, or removes the file for a new chat.
- A second SessionStart hook writes the session's ID. Codex runs it at the first message, and again after `/new`, `/clear` or `/resume`.
- The wrapper starts Codex with `codex-rex-resume` as its `argv[0]`. The `resume.trust.codex-*` rules in Rex's `init.lua` detect that name, so Rex starts the `codex-rex-resume` script in the pane. It ignores its arguments and opens the recorded session.

A session chosen with `/resume` or from the picker is recorded only at its first message there. A Codex started with a flag that the rules do not list does not come back.

A rule that detects `codex-raw` and sets `run` works too, but the app shows a warning for each rule that has both `run` and a matcher.

The `rex` skill in `home/packages/ai/skills/` replaces Rex's own, because that one runs the `rex` on `PATH`, which on macOS can be older than the server. It prints the installed CLI's guide, so a new version needs no change here.
`agent-messaging` and `subagents` use Rex as their transport.

## Neovim

`rex.nix` binds `ctrl+hjkl` to a function that leaves the key to Neovim when it is in the foreground, and moves the focus between panes otherwise.
`nvim/lua/keymaps.lua` moves between windows, and at the edge runs `rex focus DIRECTION`.
It uses `vim.system()` without `:wait()`, which would freeze the editor on a slow server.
