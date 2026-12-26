{
  lib,
  nurPkgs,
  ...
}: {
  home.packages = [nurPkgs.rex];

  # Nix updates the app, so Sparkle must not replace its bundle. Rex sets
  # Sparkle's own SU* keys from these two at launch.
  targets.darwin.defaults."com.superlogical.rex" = {
    RexAppUpdateCheckFrequency = "manual";
    RexAppUpdateAutomation = "notify";
  };

  # Rex's settings app writes its own shortcuts to
  # ~/Library/Application Support/com.superlogical.rex/Shortcuts/shortcuts.json,
  # and those win over this file: keep that one empty.
  xdg.configFile."rex/init.lua".onChange = ''
    run ${lib.getExe nurPkgs.rex} --autostart=false config reload || true
  '';
  xdg.configFile."rex/init.lua".text = ''
    rex.bind("ctrl+b>c", "client.tab.new")
    rex.bind("ctrl+b>x", "client.tab.close")
    rex.bind("ctrl+b>z", "pane.zoom")
    rex.bind("ctrl+b>v", "pane.split", { direction = "right" })
    rex.bind("ctrl+b>s", "pane.split", { direction = "down" })
    rex.bind("ctrl+b>b", "client.sidebar.toggle")
    rex.bind("ctrl+b>n", "client.tab.next")
    rex.bind("ctrl+b>p", "client.tab.previous")
    rex.bind("ctrl+b>shift+4", "session.rename")
    rex.unbind("shift+cmd+enter")

    -- Neovim gets ctrl+hjkl and moves between its own windows, then calls `rex focus` at its edge (nvim/lua/keymaps.lua).
    local terminal = "com.superlogical.terminal"
    for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
      rex.bind("ctrl+" .. key, function(ctx)
        local ok, p = pcall(rex.block.call, terminal, "process", { block_id = ctx.block_id })
        local fg = ok and p and p.foreground
        if fg and fg.name and fg.name:find("nvim", 1, true) then
          return false
        end
        rex.session.focus_direction{ direction = direction }
        return true
      end)
    end
  '';
}
