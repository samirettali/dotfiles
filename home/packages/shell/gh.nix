{
  config,
  pkgs,
  ...
}: let
  # gh logs in to several accounts, and only one is active. Inside a GitHub
  # repository whose owner is one of them, this wrapper runs gh as that
  # account, so that agents' shells, which load no direnv, pick it too.
  gh = pkgs.symlinkJoin {
    name = "gh-${pkgs.gh.version}";
    paths = [pkgs.gh];
    postBuild = ''
      rm $out/bin/gh
      cat > $out/bin/gh <<'EOF'
      #!${pkgs.runtimeShell}
      real=${pkgs.gh}/bin/gh
      if [ -z "''${GH_TOKEN:-}" ] && [ "''${1:-}" != auth ]; then
        url=$(${pkgs.git}/bin/git remote get-url origin 2>/dev/null) || url=
        owner=$(printf '%s\n' "$url" | ${pkgs.gnused}/bin/sed -nE 's#^(git@github\.com:|ssh://git@github\.com/|https://github\.com/)([^/]+)/.*#\2#p')
        if [ -n "$owner" ] && token=$("$real" auth token -h github.com -u "$owner" 2>/dev/null); then
          export GH_TOKEN="$token"
        fi
      fi
      exec "$real" "$@"
      EOF
      chmod +x $out/bin/gh
    '';
    inherit (pkgs.gh) meta;
  };
in {
  programs = {
    gh = {
      enable = true;
      package = gh;
      settings = {
        git_protocol = "ssh";
      };
    };
    gh-dash = {
      enable = config.programs.gh.enable;
    };
  };
}
