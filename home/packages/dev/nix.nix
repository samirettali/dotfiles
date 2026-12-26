{
  inputs,
  pkgs,
  ...
}: {
  home.packages = with pkgs; [
    alejandra
    deadnix
    inputs.nixpkgs-pinned.legacyPackages.${stdenv.hostPlatform.system}.nixd # TODO: use nixpkgs', see flake.nix
    statix
  ];

  dotfiles.neovim.lspServers = ["nixd"];
}
