You are on `andromeda`, my Linux server (Ubuntu ARM). There is no interactive
desktop session or physical display. Headless browsers and browser automation
still work; use the relevant skill when the task requires inspecting or testing
a website.

- Nix does **not** own this machine: `~/dev/dotfiles` owns only my user profile
  (its modules, composed in `~/dev/servers/home` as
  `homeConfigurations.andromeda`), so `machines/` and everything under `home/mac`
  does not apply here.
- The system and the services belong to `~/dev/servers` — Ansible for anything
  needing root, Docker Compose for the containers. If a change needs root, it
  goes there, not here.
- `make build` in `~/dev/dotfiles` activates `~/dev/servers/home`'s
  `homeConfigurations.andromeda`, built with this checkout, without sudo.
