{lib, ...}: {
  options = {
    dotfiles = {
      programs = {
        ansible.enable = lib.mkEnableOption "Ansible tooling";
        git-sync.enable = lib.mkEnableOption "git-sync";
        codex-usage.enable = lib.mkEnableOption "publishing the limits of this machine's Codex account";
      };

      # The module that installs a language server names it here, so Neovim
      # enables only the servers this machine has.
      neovim.lspServers = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
      };

      # Language server settings that Neovim and Zed both send to the server,
      # keyed by the server's settings section ("rust-analyzer", "gopls"),
      # which is also the server's key in Zed's `lsp` setting.
      lspSettings = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = {};
      };
    };

    features = {
      rust = lib.mkEnableOption "Rust tooling";
      security = lib.mkEnableOption "security tooling";
      android = lib.mkEnableOption "Android device tooling";
      web3 = lib.mkEnableOption "Web3 tooling";
      zig = lib.mkEnableOption "Zig tooling";
      java = lib.mkEnableOption "Java tooling";
      js = lib.mkOption {
        type = lib.types.enum [false "minimal" "full"];
        default = false;
      };
      c = lib.mkOption {
        type = lib.types.enum [false "minimal" "full"];
        default = false;
      };
      go = lib.mkEnableOption "Go tooling";
      godot = lib.mkEnableOption "Godot engine";
      python = lib.mkOption {
        type = lib.types.enum [false "minimal" "full"];
        default = false;
      };
    };
  };
}
