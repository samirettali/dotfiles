{
  config,
  lib,
  pkgs,
  ...
}: let
  gotoolsWithoutModernize = pkgs.symlinkJoin {
    name = "gotools-without-modernize";
    paths = [pkgs.gotools];
    postBuild = ''
      rm -f "$out/bin/modernize"
    '';
  };
in {
  programs = {
    go = {
      enable = config.features.go;
      package = pkgs.go_1_27;
      telemetry.mode = "off";
    };
  };

  home.packages = with pkgs;
    lib.optionals config.features.go [
      air
      delve
      go-tools
      gofumpt
      golangci-lint
      golangci-lint-langserver
      gopls
      gotest
      gotoolsWithoutModernize # TODO: https://github.com/NixOS/nixpkgs/issues/509480
      mockgen
      protobuf
      protoc-gen-go
      protoc-gen-go-grpc
      oapi-codegen
      revive
      (go-migrate.overrideAttrs
        (_oldAttrs: {
          tags = ["postgres"];
        }))
    ];

  dotfiles.neovim.lspServers = lib.optionals config.features.go ["gopls" "golangci_lint_ls"];

  dotfiles.lspSettings = lib.optionalAttrs config.features.go {
    gopls = {
      gofumpt = true;
      codelenses = {
        generate = true;
        regenerate_cgo = true;
        run_govulncheck = true;
        test = true;
        tidy = true;
        upgrade_dependency = true;
        vendor = true;
      };
      # Off in both editors; Zed would otherwise turn them all on.
      hints = {
        assignVariableTypes = false;
        compositeLiteralFields = false;
        compositeLiteralTypes = false;
        constantValues = false;
        functionTypeParameters = false;
        parameterNames = false;
        rangeVariableTypes = false;
      };
      # Every other analyzer is already on by default.
      analyses.shadow = true;
      usePlaceholders = true;
      staticcheck = true;
      directoryFilters = ["-.git" "-.vscode" "-.idea" "-.vscode-test" "-node_modules"];
      semanticTokens = true;
      # workspace/symbol skips dependencies and the standard library.
      symbolScope = "workspace";
    };
  };
}
