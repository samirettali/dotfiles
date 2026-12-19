{
  programs.desktoppr = {
    enable = true;
    settings = {
      # A path outside the store: desktoppr crashes on a screen whose wallpaper
      # is a store path the garbage collector already removed.
      picture = "/System/Library/Desktop Pictures/Solid Colors/Black.png";
      color = "000000";
      scale = "fill";
      setOnlyOnce = false;
    };
  };
}
