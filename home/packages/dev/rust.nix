{
  config,
  pkgs,
  lib,
  ...
}: {
  programs.cargo = {
    enable = config.features.rust;
    # targets = lib.optionals pkgs.stdenv.hostPlatform.isLinux ["x86_64-unknown-linux-gnu"]; # TODO: is this needed?
  };

  home.packages = with pkgs;
    lib.optionals config.features.rust [
      rust-analyzer
      rustc
      rustfmt
      clippy
      llvmPackages_22.lldb # debugging. TODO: back to lldb once 23 builds on darwin
      cargo-geiger
      libiconv
    ];

  home.sessionVariables = lib.optionalAttrs config.features.rust {
    LIBRARY_PATH = ''${lib.makeLibraryPath [pkgs.libiconv]}''${LIBRARY_PATH:+:$LIBRARY_PATH}'';
    RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
  };

  dotfiles.neovim.lspServers = lib.optionals config.features.rust ["rust_analyzer"];

  dotfiles.lspSettings = lib.optionalAttrs config.features.rust {
    rust-analyzer = {
      check.command = "clippy";
      cargo.features = "all";
      # What the compiler inserts on its own, for learning Rust. They show only
      # when inlay hints are on.
      inlayHints = {
        lifetimeElisionHints.enable = "skip_trivial";
        # Auto-borrows and auto-derefs only.
        expressionAdjustmentHints.enable = "reborrow";
        bindingModeHints.enable = true;
        closureCaptureHints.enable = true;
        # Only values whose drop runs code: String, Vec, Box.
        implicitDrops.enable = "with_drop_glue";
      };
    };
  };
}
