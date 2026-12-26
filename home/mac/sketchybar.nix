{
  config,
  lib,
  pkgs,
  vars,
  ...
}: let
  sketchybarExe = lib.getExe config.programs.sketchybar.package;

  luaposixPackage = pkgs.callPackage ./luaposix.nix {
    inherit (pkgs.lua55Packages) buildLuarocksPackage;
  };

  luaPackage =
    pkgs.lua5_5.withPackages
    (ps:
      with ps; [
        cjson
        pkgs.sbarlua
        luaposixPackage
      ]);

  rexSketchybar = pkgs.callPackage ../packages/shell/scripts/rex-sketchybar.nix {
    sketchybar = config.programs.sketchybar.package;
    # Rex is installed by hand and puts no CLI on PATH.
    rex = "/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex";
  };

  mailSketchybar = pkgs.callPackage ../packages/shell/scripts/mail-sketchybar.nix {
    sketchybar = config.programs.sketchybar.package;
    rbw = config.programs.rbw.package;
  };

  gasSketchybar = pkgs.callPackage ../packages/shell/scripts/gas-sketchybar.nix {
    sketchybar = config.programs.sketchybar.package;
    rbw = config.programs.rbw.package;
  };

  marketSketchybar = pkgs.callPackage ../packages/shell/scripts/market-sketchybar.nix {
    sketchybar = config.programs.sketchybar.package;
  };

  aiUsage = pkgs.callPackage ../packages/shell/scripts/ai-usage.nix {
    runtimePackages = [
      config.programs.sketchybar.package
      config.programs.codex.package
      config.programs.antigravity-cli.package
    ];
  };

  # The market popup's status dots, one PNG per status.
  marketDots = pkgs.runCommand "sketchybar-market-dots" {} ''
    ${lib.getExe pkgs.python3} ${./sketchybar-dots.py} $out
  '';

  # Every price followed, in the order the popup lists them. Crypto comes from
  # Binance against USDT; stocks, indices, currencies and commodities
  # from Yahoo Finance under Yahoo's symbol. TradingView, under its own symbol,
  # says which session each Yahoo market is in. Only crypto and stocks have a
  # market cap, and so a figure in the bar.
  markets = let
    crypto = name: {
      symbol = "${name}USDT";
      source = "binance";
      group = "crypto";
      inherit name;
    };
    stock = exchange: symbol: {
      inherit symbol;
      source = "yahoo";
      group = "stocks";
      name = symbol;
      tradingview = "${exchange}:${symbol}";
    };
    other = group: symbol: name: tradingview: {
      inherit group symbol name tradingview;
      source = "yahoo";
    };
  in
    builtins.toFile "markets.json" (builtins.toJSON [
      (crypto "BTC")
      (crypto "ETH")
      (crypto "AAVE")
      (crypto "SOL")
      (stock "NASDAQ" "GOOG")
      (stock "NASDAQ" "NVDA")
      (stock "NYSE" "NET")
      (stock "NYSE" "SNOW")
      (stock "NASDAQ" "SPCX")
      (stock "NASDAQ" "INTC")
      (stock "NASDAQ" "AAOI")
      # Vanguard's FTSE Global All-Cap ETF: VALL elsewhere, VGLA on Xetra.
      (other "indices" "VGLA.DE" "VALL" "XETR:VGLA" // {decimals = 3;})
      (other "indices" "^GSPC" "SPX" "SP:SPX")
      (other "indices" "^NDX" "NDX" "NASDAQ:NDX")
      # Expected volatility: of the S&P 500, Treasuries, gold and oil.
      (other "volatility" "^VIX" "VIX" "CBOE:VIX")
      (other "volatility" "^MOVE" "MOVE" "TVC:MOVE")
      (other "volatility" "^GVZ" "GVZ" "CBOE:GVZ")
      (other "volatility" "^OVX" "OVX" "CBOE:OVX")
      (other "forex" "EURUSD=X" "EURUSD" "FX:EURUSD" // {decimals = 4;})
      (other "forex" "GBPUSD=X" "GBPUSD" "FX:GBPUSD" // {decimals = 4;})
      (other "forex" "USDJPY=X" "USDJPY" "FX:USDJPY")
      (other "commodities" "GC=F" "GOLD" "COMEX:GC1!")
      (other "commodities" "CL=F" "OIL" "NYMEX:CL1!")
      (other "commodities" "SI=F" "SILVER" "COMEX:SI1!")
    ]);
in {
  programs.sketchybar = {
    enable = true;
    inherit luaPackage;
  };

  # `extraPackages` only reaches Sketchybar's PATH. A font in home.packages is
  # linked into ~/Library/Fonts/HomeManager, where macOS finds it.
  home.packages = [pkgs.sketchybar-app-font];

  # Holds a connection open to each Rex server and triggers the `rex_agents`
  # event. `local` is this Mac's server, the others are hosts saved in Rex.
  launchd.agents.rex-sketchybar = {
    enable = config.programs.sketchybar.enable;
    config = {
      ProgramArguments = [(lib.getExe rexSketchybar) "watch" "local" "andromeda" "vega"];
      RunAtLoad = true;
      KeepAlive = true;
      ProcessType = "Background";
      StandardOutPath = "${config.home.homeDirectory}/Library/Logs/rex-sketchybar.log";
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/rex-sketchybar.err.log";
    };
  };

  # Holds Fastmail's JMAP event stream open and triggers the `mail_unread` event.
  launchd.agents.mail-sketchybar = {
    enable = config.programs.sketchybar.enable && config.programs.rbw.enable;
    config = {
      ProgramArguments = [(lib.getExe mailSketchybar)];
      RunAtLoad = true;
      KeepAlive = true;
      ProcessType = "Background";
      StandardOutPath = "${config.home.homeDirectory}/Library/Logs/mail-sketchybar.log";
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/mail-sketchybar.err.log";
    };
  };

  # Holds an Infura `newHeads` subscription open and triggers the `gas_price` event.
  launchd.agents.gas-sketchybar = {
    enable = config.programs.sketchybar.enable && config.programs.rbw.enable;
    config = {
      ProgramArguments = [(lib.getExe gasSketchybar)];
      RunAtLoad = true;
      KeepAlive = true;
      ProcessType = "Background";
      StandardOutPath = "${config.home.homeDirectory}/Library/Logs/gas-sketchybar.log";
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/gas-sketchybar.err.log";
    };
  };

  # Holds Binance's and Yahoo Finance's price streams open and triggers the
  # `market_update` event.
  launchd.agents.market-sketchybar = {
    enable = config.programs.sketchybar.enable;
    config = {
      ProgramArguments = [(lib.getExe marketSketchybar) markets];
      RunAtLoad = true;
      KeepAlive = true;
      ProcessType = "Background";
      StandardOutPath = "${config.home.homeDirectory}/Library/Logs/market-sketchybar.log";
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/market-sketchybar.err.log";
    };
  };

  # Follows the usage limits every machine publishes, asks Codex and Antigravity
  # for this Mac's, and triggers the `ai_usage` event.
  launchd.agents.ai-usage = {
    enable = config.programs.sketchybar.enable;
    config = {
      ProgramArguments = [(lib.getExe aiUsage) "watch"];
      RunAtLoad = true;
      KeepAlive = true;
      ProcessType = "Background";
      StandardOutPath = "${config.home.homeDirectory}/Library/Logs/ai-usage.log";
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/ai-usage.err.log";
    };
  };

  programs.aerospace.settings.exec-on-workspace-change = lib.mkIf (config.programs.aerospace.enable && config.programs.sketchybar.enable) [
    "/bin/bash"
    "-c"
    "${sketchybarExe} --trigger aerospace_workspace_change FOCUSED_WORKSPACE=$AEROSPACE_FOCUSED_WORKSPACE PREV_WORKSPACE=$AEROSPACE_PREV_WORKSPACE"
  ];

  xdg.configFile = {
    "sketchybar" = {
      enable = config.programs.sketchybar.enable;
      force = true;
      source = ../dotfiles/sketchybar;
      recursive = true;
      onChange = ''
        /bin/launchctl kickstart -k "gui/$UID/org.nix-community.home.sketchybar" 2>/dev/null || true
      '';
    };
    "sketchybar/sketchybarrc" = {
      enable = config.programs.sketchybar.enable;
      executable = true;
      force = true;
      text = ''
        #!/usr/bin/env ${lib.getExe config.programs.sketchybar.luaPackage}
        SKETCHYBAR_BIN = "${sketchybarExe}"
        REX_SKETCHYBAR_BIN = "${lib.getExe rexSketchybar}"
        MARKETS = "${markets}"
        MARKET_DOTS = "${marketDots}"
        -- vars.font in flake.nix, shared with Ghostty, Zed and sottomano.
        FONT = "${vars.font.name}"
        require("init")
      '';
    };
  };
}
