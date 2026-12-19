{
  # Rex's settings app writes its own shortcuts to
  # ~/Library/Application Support/com.superlogical.rex/Shortcuts/shortcuts.json,
  # and those win over this file: keep that one empty.
  xdg.configFile."rex/init.lua".text = ''
    rex.bind("ctrl+b>z", "pane.zoom")
    rex.unbind("shift+cmd+enter")
  '';
}
