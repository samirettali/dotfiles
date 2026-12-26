{
  inputs,
  pkgs,
  ...
}: {
  home.packages = with pkgs; [
    inputs.nixpkgs-pinned.legacyPackages.${stdenv.hostPlatform.system}.colima # TODO: use nixpkgs', see flake.nix
    docker-client
    docker-compose
  ];

  home.file.".docker/cli-plugins/docker-compose".source = "${pkgs.docker-compose}/libexec/docker/cli-plugins/docker-compose";
}
