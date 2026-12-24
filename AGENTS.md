# AGENTS.md

Nix flake dotfiles managing macOS with nix-darwin and NixOS with home-manager.
Hosts are `mbp` (darwin), and `andromeda`, `vega` and `orion` (home-manager only).

This repository also carries `settali`, the work Mac, which company policy keeps
off nix: it is configured from `chezmoi/` with Homebrew, and it appears in no
flake output. See "The work Mac" below.

## Commands

- `make build` — rebuild the current host: nix-darwin on mbp, `servers`' `home/flake.nix` on a server.
- `make fmt` — format Git-tracked Nix files with `alejandra`. Run before committing.
- `make check` — format/lint checks, offline tests, supported-host evaluation and chezmoi render verification; see `docs/checks.md`.
- `make models` — refresh pinned OpenRouter provider limits, then run `make build`.
- `make update` — run `nix flake update`, then write an HTML report under `~/.cache/flake-update/` with the commits between the old and new source of every package it bumps on this host. Checkboxes select a whole package or single commits, and Copy puts them on the clipboard to paste to an agent.
- `make chezmoi` — render the work Mac's configuration into `chezmoi/`. Run on `mbp`.
- `make claude-cloud` — render Claude Code's settings and skills for its cloud sessions into `claude-cloud/home/`. Run on `mbp`; see `docs/ai/claude-cloud.md`.

Evaluate one option without building:

```sh
nix eval '.#darwinConfigurations.mbp.config.home-manager.users.samir.<option>'
```

The `warning: Git tree ... is dirty` line during evaluation is benign.

## Conventions

- Use concise, lowercase Conventional Commit subjects: `type(scope): subject`.
- Add a commit body only when it explains a useful reason.
- New files are invisible to the flake until staged. Run `git add -N <file>` before evaluation.
- Always commit with an explicit pathspec because files may only be staged for flake evaluation.
- A change to anything the work Mac render copies includes its `make chezmoi` output in the same commit. Run `make check` before committing: it fails on a render left behind.
- Avoid repeated full rebuilds while iterating. Test the tool directly, then move the settled change back into Nix.
- Never use `mkOutOfStoreSymlink` or non-store symlinks unless Samir agrees.
- Keep comments sparse.
- Keep this file limited to cross-cutting guidance. Put subsystem decisions in `docs/` and link them below.

## Structure

- `flake.nix` wires inputs and hosts through `mkHomeManagerConfig`.
- `inputs` reaches home-manager modules through `extraSpecialArgs`.
- `machines/<host>.nix` contains host and system configuration.
- `home/` contains user configuration.
- `home/packages/{shell,dev,desktop}/` use one file per tool, imported by each directory's `default.nix`.
- Each host passes the features it turns on through `mkHomeManagerConfig { features = ...; }`; every feature is off by default.
- `js` and `python` are `false`, `"minimal"`, or `"full"`; other features are booleans.
- Use the `nurPkgs` special argument instead of expanding `samirettali-nur.packages.${system}`.

## Repository ownership

`andromeda` (Ubuntu, ARM), `vega` and `orion` (Ubuntu, x86_64) are servers where
Nix owns only Samir's user profile. This repository has their modules
(`home/server.nix`, `home/ai.nix` and the rest) and `lib.mkServerHome`, which
builds a profile from them. The private `servers` repository composes each
host's profile in `home/flake.nix`, with what only that host runs, and takes
this repository as its `dotfiles` input. On a server, `make build` builds
`~/dev/servers/home` with `--override-input dotfiles` set to this checkout.
Never add a server's `homeConfigurations` here: `make build` would activate it
without what that host runs.

| Layer | Owner | Contents |
| --- | --- | --- |
| System | `servers`, Ansible roles | OS packages, Docker, SSH, and anything requiring root |
| Services | `servers`, Compose and Ansible | Containers, mounted configuration, and rendered environment files |
| User profile | this repository, home-manager | Shell, Neovim, CLI tools, and agents |
| Server profiles | `servers`, `home/flake.nix` | Each server's composition of this repository's modules, and what only that host runs |
| Home-manager bootstrap | `servers`, `home-manager` role | Nix installation, clone, build, and activation |

Use Ansible for anything requiring root or needed before Nix works.
Use this repository for files under `/home/samir`.

Store service secrets in the `servers` ansible-vault.
Store secrets consumed by Samir's tools in the rbw vault; the tools read them with `rbw get`.

Use `infra` for account-wide resources on third-party systems.
Use each project's `infra/` directory for resources that share that project's lifecycle.

## The work Mac

`settali` cannot run nix, so Homebrew installs the tools from `chezmoi/dot_Brewfile`
and chezmoi copies the configuration from `chezmoi/`. A file that needs a value
from the machine ends in `.tmpl`.

An app of Samir's that runs on both machines is configured once, in nix, and
copied: `make chezmoi` on `mbp` renders what home-manager builds into
`chezmoi/`. Commit that, then `chezmoi apply` on `settali`. Adding a file to the
render, and correcting the home directory and the identity it carries, are in
`docs/chezmoi-render.md`.

What the render does not produce is written straight into `chezmoi/` and kept in
step by hand, and it is only what nix has no equivalent of: `dot_Brewfile`, the
Neovim plugins only the work Mac loads, the language servers it enables
(`dot_config/nvim/lua/lsp-servers.lua`, in step with `dot_Brewfile`),
`dot_config/sottomano/emoji.json`, which sottomano does not ship yet, and
`run_onchange_after_twg-skills.sh`, which links the Teamwork Graph CLI's skills
for Claude Code; twg owns their content, and its upkeep job refreshes it.

Two rules for the work copy:

- Name every command by absolute path: `/opt/homebrew/bin/jq`,
  `{{ .chezmoi.homeDir }}/go/bin/spotctl`. Store paths do not exist there, and an
  app launched by launchd has neither Homebrew nor `~/go/bin` on its PATH.
- Leave out whatever that machine has not got — the rbw vault, the sketchybar
  hooks — and keep anything company-specific out of this repository.

## Adding packages

- Prefer a home-manager `programs.<name>` or `services.<name>` module over `home.packages`.
- Add shell tools in `home/packages/shell/<name>.nix` and import them from `default.nix`.
- Keep the intentionally commented package entries in `home/packages/shell/default.nix`.

## Subsystem documentation

Read the matching document before changing that subsystem:

- `docs/ai/pi-models.md` — pi model registry, provider pinning, and limit synchronization.
- `docs/ai/pi-development.md` — editing and type-checking Pi extensions with the Nix-backed development shell.
- `docs/ai/design-skill.md` — shared UX guidance, project-owned style, sources, and review cases.
- `docs/ai/skill-invocation.md` — manual skill discovery and per-agent metadata.
- `docs/ai/firecrawl.md` — shared search CLI, vault credentials, costs, and disabled feedback.
- `docs/ai/browser-skill.md` — shared CDP overlay, action locking, filtered logs and tests.
- `docs/ai/claude-cloud.md` — Claude Code's cloud sessions: the render, the environment's setup script, and what the container lacks.
- `docs/checks.md` — individual verification targets, CI and Home Manager-only Linux activation.
- `docs/chromium-sandbox.md` — andromeda sandbox findings and the unapproved host-policy path.
- `docs/herdr.md` — patched fork, declarative agent integrations, builds, testing, and Neovim navigation.
- `docs/sketchybar.md` — pending agents, Claude usage, mail and Ethereum gas.
- `docs/macos-tcc.md` — permissions, application signatures, and stable launch paths.
- `docs/helium.md` — the Chromium side: re-signing, Widevine, pinned extensions.
- `docs/chezmoi-render.md` — rendering the work Mac's configuration from what nix builds for `mbp`.
- `docs/bootstrap.md` — setting up a new Mac, and the settings that stay manual.

## Skills

- `home/packages/ai/coding-agent-skills.nix` is the shared skill registry for all agents.
- External skills are pinned as `flake = false` inputs and updated with `nix flake update`.
- Repository skills live in `.agents/skills/<name>/`.
- Claude Code reaches repository skills through `.claude/skills/<name>` symlinks.
- Follow `.agents/skills/add-skill` when adding a skill.
- Cross-harness delegation uses the instruction-only Herdr protocol in `home/packages/ai/skills/subagents/SKILL.md`; role/model policy is forwarded through the hierarchy, with no persistent registry or watchdog.

## Agent instructions

`home/packages/ai/agents.md` is the instruction file every agent shares.
`agents.nix` appends `personal.md`, `projects.md` and, under "This machine",
`machines/<host>.md`, then writes the result to `~/.claude/CLAUDE.md`,
`~/.codex/AGENTS.md`, `~/.pi/agent/AGENTS.md` and `~/.gemini/config/AGENTS.md`:
read-only store symlinks that change on the next switch.

The work Mac builds it from `chezmoi/.chezmoitemplates/agents-md`, which leaves
out `personal.md` and `projects.md` and picks the machine file from `.profile`.
A Claude Code cloud session builds it in `claude-cloud/setup.sh`, with
`machines/claude-cloud.md`.

## MCP servers

Declare MCP servers once in `home/packages/ai/mcp.nix`.
Home-manager exposes them to Claude Code, Codex, and pi.
Treat vendor plugin instructions as an MCP declaration plus any required skills.
Do not install a Claude-only plugin when the shared configuration can represent it.

## Known gotchas

- `mbp` evaluates cleanly.
- Verify tool configuration against the installed version rather than memory.
- Lazygit uses `git.pagers`, not the former `git.paging` option.
- Difftastic's home-manager module writes `programs.git.enable`; gating it on that option causes recursion.
