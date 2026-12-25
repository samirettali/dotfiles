# Rex

Read this before changing the Rex configuration, its agent hooks, or its Neovim integration.

## Installation

- On `mbp` the app is installed by hand in `/Applications` and updates itself. [#29](https://github.com/samirettali/dotfiles/issues/29) moves it to the NUR package.
- On `andromeda` and `vega` the `rex` Ansible role of the `servers` repository installs it from Superlogical's apt repository. The login server listens on the tailnet, port 7297.
- `home/mac/rex.nix` writes `~/.config/rex/init.lua`. `home/linux-shell.nix` adds the terminfo entry.

The app keeps its CLI inside its bundle and does not put it on `PATH`: use `$REX_BIN_DIR/rex` in a Rex terminal.
`rex -S HOST` runs any command against a saved host.

## Agents

Claude Code, Codex, pi and agy report their state to Rex by themselves, with an escape sequence. `docs/sketchybar.md` covers how the bar reads it.

`rex skill setup` installs a SessionStart hook and a skill by editing each agent's files, which are store links here. Nix writes the same things:

| Agent | Hook | Where |
| --- | --- | --- |
| Claude Code | SessionStart | `claude-code.nix` |
| Codex | SessionStart | `codex.nix`, `hooks.json` and the trust entry in `config.toml` |
| pi | none: Rex has no hook for it | |

The hook tells the agent which terminal it runs in. For Claude Code it also lets Rex resume the session after a server restart; pi reports its own resume command.

`codex.nix` computes the hash with which Codex trusts the hook, from the hook itself. If Codex changes how it computes it, it asks to trust the hook at the first start after a switch.

The `rex` skill in `home/packages/ai/skills/` replaces Rex's own, because that one runs a `rex` that is not on `PATH` on macOS. It prints the installed CLI's guide, so a new version needs no change here.
`agent-messaging` and `subagents` use Rex as their transport.

## Neovim

`rex.nix` binds `ctrl+hjkl` to a function that leaves the key to Neovim when it is in the foreground, and moves the focus between panes otherwise.
`nvim/lua/keymaps.lua` moves between windows, and at the edge runs `rex focus DIRECTION`.
It uses `vim.system()` without `:wait()`, which would freeze the editor on a slow server.
