# Sketchybar integrations

Read this before changing the workspace, pending-agent, AI usage, mail, gas, or market items.

## AeroSpace workspaces

`items/aerospace.lua` discovers workspaces through AeroSpace's Unix socket.
Launchd does not guarantee that AeroSpace starts before Sketchybar.
Keep the hidden bootstrap item retrying once per second until discovery succeeds, then disable its timer.
Do not replace this with launch ordering or a fixed startup delay.

## Pending Rex agents

`items/rex.lua` shows the agents that wait for you, on this Mac and on the Rex hosts.
It counts `blocked` and `error` in red and `done` in turquoise, never `working` or `idle`.
Its popup contains one clickable row per agent.

`rex-sketchybar` lives under `home/packages/shell/scripts/`.
A LaunchAgent in `home/mac/sketchybar.nix` names the hosts, keeps one `rex do rex-agents.lua --all` open to each, and triggers the `rex_agents` event.
Nothing polls.

- The agents report their own state to Rex (OSC 7501): no hook is involved.
  Only the record without an ID is the agent's; the others are its subagents.
  In an event that ID is an empty string, which is true in Lua.
- `rex events --all` does not deliver the terminals' status events. A Lua script with `rex.on` and `--all` does, for every session, new ones included.
- The script reads every agent again on every change of state.
  An event describes one block, so accumulating payloads would drift after a missed message.
- `done` leaves the bar when you look at the agent, and only the app knows that.
  The app writes it to its preferences, `Workspace.programActivitySeen`, within 0.1 seconds: a `receipts` entry with the block and the time of the `done` record, in milliseconds.
  The watcher reads the file when it changes.
  The app keeps the last 1000 receipts, so a turn older than all of them counts as seen.
  The format is undocumented: if a Rex update changes it, `done` stops counting, and the reason is in `~/Library/Logs/rex-sketchybar.err.log`.
- A host that has not answered for 30 seconds shows a grey dot and an "unreachable" row, only if it had agents: zero would be a lie.
  The script prints a line every 30 seconds, so the watcher notices a connection that died during sleep.
- A click performs the app's `session.select` on the agent's server, which opens its tab, then `rex focus`, which focuses its pane. `rex focus` alone is not enough: it moves the server's active tab, and the app keeps its own.
- `session.select` needs Remote Control, set by hand in Rex's settings under General. It also lets every program on a connected server drive the app. With it off, a click opens the session and leaves its tab as it was.
  The client action `session.select` would do both, but it needs Remote Control, which is off.
  macOS asks once to let Sketchybar control Rex.
- Rex is not installed from nix, so `sketchybar.nix` names its CLI inside `/Applications/Rex.app`.

## Spotify now playing

`items/spotify.lua` listens to Spotify's `com.spotify.client.PlaybackStateChanged` distributed notification, which carries state, title, artist and track URI, so track changes need no polling.
Sketchybar's `media_change` never fires on macOS 26: MediaRemote now requires an Apple entitlement.
The item sets `updates=on` because the default, `when_shown`, drops events while it is hidden.
A JXA query covers startup, wake and unlock, when notifications may have been missed.
Keep the item hidden when Spotify has no track, and derive Sottotesto links from Spotify's track URI.
The item sits on the left between the window title and the alert items, behind a separator of its own that hides with it.

## Fastmail unread

`items/mail.lua` shows the unread count of the Fastmail inbox, hidden at zero.
Clicking it opens the inbox in the browser.

`mail-sketchybar` lives under `home/packages/shell/scripts/`.
A LaunchAgent in `home/mac/sketchybar.nix` holds Fastmail's JMAP event source, a Server-Sent Events stream, and triggers the `mail_unread` event.
Nothing polls.

- The token is the read-only JMAP API token `fastmail-api-key` in the rbw vault, with the Email scope only.
  The watcher reads it from `FASTMAIL_API_KEY`, which the Nix wrapper exports from the vault.
- The wrapper checks `rbw unlocked` before `rbw get`: on a locked vault `rbw get` opens a pinentry prompt from a background process.
  While the vault is locked, it retries every minute.
- On a 401 or 403 the watcher waits a minute and exits, and launchd starts the wrapper again, which reads the token again.
- Fastmail ignores ping intervals below 30 seconds.
  The watcher treats 75 seconds of silence as a dead connection, which is also how sleep shows up, and reconnects.
- Count with `Mailbox/get` on every `state` event.
  The first `state` arrives on connect, so a reconnect recounts what changed while the stream was down.

## Ethereum gas

`items/gas.lua` shows the Ethereum logo, in Ethereum's blue-violet, and the mainnet base fee in gwei.
Clicking it opens Etherscan's gas tracker.

`gas-sketchybar` lives under `home/packages/shell/scripts/`.
A LaunchAgent in `home/mac/sketchybar.nix` holds an `eth_subscribe newHeads` subscription on Infura's WebSocket and triggers the `gas_price` event.
Nothing polls.

- The key is `infura-api-key-3` in the rbw vault, exported as `INFURA_API_KEY` by the wrapper the same way as the Fastmail token, with the same wait while the vault is locked and the same exit on a 401 or 403.
- Every block header carries `baseFeePerGas`, so the base fee costs no request beyond the subscription.
  The priority fee would cost an `eth_maxPriorityFeePerGas` call per block, and is left out.
- The watcher triggers on every block, not only on a change, so a restarted Sketchybar shows the fee again within one block.
  The fee is rounded to two significant digits below 1 gwei, one decimal below 10, whole numbers above, choosing the format from the rounded value.
- The item sits between the market prices and the AI usage, behind its own separator, which hides with the item.
- A block is due every 12 seconds, so 60 seconds of silence counts as a dead connection and the watcher reconnects.
- While the subscription is down, the last fee turns grey. The first block after a reconnect restores it.
- The item also turns grey on `system_woke`: the watcher's timeouts run on a monotonic clock that stops during sleep, so a dead socket can take up to a minute after wake to notice.
- `publicnode` closed the subscription on a keepalive timeout when tested; `wss://eth.drpc.org` worked without a key.

## Market prices

`items/market.lua` shows a chart icon and two figures, crypto then stocks: the change of each side's total market cap.
The list lives in `home/mac/sketchybar.nix`, in popup order; `sketchybarrc` hands its JSON to the item as `MARKETS`, and the LaunchAgent passes the same file to the watcher.
Clicking the item opens a popup with every market under a Crypto, a Stocks, an Indices, a Volatility, a Forex and a Commodities heading. Crypto and stocks are sorted by market cap, largest first; the other groups keep the list's order.
Indices, currencies and commodities come from Yahoo; they have no market cap, so they get no figure in the bar.
VALL, Vanguard's FTSE Global All-Cap ETF, sits under Indices: as a stock, its cap would count in the stocks figure. Its Xetra ticker is `VGLA`, so the list follows `VGLA.DE` in euros and shows it as VALL.
Volatility holds the volatility the options market expects, not prices: VIX for the S&P 500, MOVE for Treasuries, GVZ for gold and OVX for oil. Yahoo names `^MOVE` wrongly, but its value matches TradingView's `TVC:MOVE`.
A row reads name, price and change. Prices carry two decimals, VALL three, EURUSD and GBPUSD four. A dot after the name shows the session in TradingView's colours: teal open, orange pre-market, light blue after-hours, purple overnight, grey closed.
A label carries one colour, so the dot is the row's background image, moved past the name by the image's `padding_left`; `home/mac/sketchybar-dots.py` draws one PNG per session at build time and `sketchybarrc` passes their directory as `MARKET_DOTS`.
Popup rows default to the bar's height, so the item sets `popup.height`; a popup cell grows to its item's background, so an invisible, taller background on a heading opens the space between groups.
Clicking a row opens the market on Binance or Yahoo Finance.
The two figures are two items, `market` and `market.stocks`, because one label carries one colour. The popup hangs from `market.stocks`, the right edge of the pair; that item stays drawn while the crypto figure shows, because Sketchybar draws no popup for an item it does not draw.

`market-sketchybar` lives under `home/packages/shell/scripts/`.
A LaunchAgent in `home/mac/sketchybar.nix` holds three WebSockets, writes `~/.cache/sketchybar/market.json` and triggers `market_update`.
It triggers at most once a second, and only when a formatted value changed.
Nothing polls, and no source needs a key.

- Crypto comes from Binance's `@ticker` streams, one update per second per pair, against USDT.
  The change is over the rolling 24 hours. Binance closes every connection after 24 hours; the watcher reconnects.
- Stocks come from Yahoo Finance's unofficial streamer, `wss://streamer.finance.yahoo.com/?version=2`: JSON carrying a base64 `PricingData` protobuf, decoded by hand.
  yfinance's `pricing.proto` names the fields. It is the only free stream found that covers small caps, pre-market and after-hours; Alpaca and Tiingo stream IEX only, Finnhub trades only, Twelve Data eight trial symbols.
- Yahoo sends a symbol only when it trades, so a price from before a reconnect may be hours old.
  Each Yahoo connection reads every stock the stream has not sent on it from `query1.finance.yahoo.com/v8/finance/chart`, replacing the old price, and retries failures every 60 seconds.
  It reads `fulldayPrice` and `fulldayChangePercent`, which include extended hours, falling back to `regularMarketPrice` against `chartPreviousClose`.
- The session comes from TradingView's quote stream, `wss://data.tradingview.com/socket.io/websocket`, used without an account as its pages use it. Each Yahoo market carries its TradingView symbol in the list, and the stream's `current_session` field is `market`, `pre_market`, `post_market`, `night` or `out_of_session`.
  Yahoo's own `currentTradingPeriod` was dropped: for futures and currencies it is a placeholder from 00:00 to 23:59, and it has no overnight session. TradingView's covers the CME's daily break, holidays and overnight trading on BOATS.
  Frames are `~m~<length>~m~<body>`; the server sends `~h~<n>` every 10 seconds and wants it echoed. TradingView pushes a session change on its own, as late as the symbol's data: futures and indices, 10 minutes late without a paid plan, change about 10 minutes after the bell. The watcher shows every session as closed while the stream is silent.
  TradingView's prices are not used: crypto updates a few times in 30 seconds against Binance's one a second, its change runs from 00:00 UTC rather than over 24 hours, futures and indices are 10 minutes late without a paid plan, and an anonymous session gets no overnight price.
- The change is always measured from the previous close. After hours field 8 measures from the regular close instead, so the watcher prefers field 47, which is absent from yfinance's proto and was read off live messages.
- `market_hours` (field 7) is 1 for crypto, 2 after-hours and 4 overnight (20:00 to 4:00 ET). Yahoo counts the overnight session as the next trading day, so the change starts again from the regular close at 20:00 ET. Proto3 omits zero, so a missing field reads as pre-market; pre-market is unverified.
- A side's figure is the change of its total market cap, live price times units outstanding, against the same total at the previous close.
  Units come once a day from `v7/finance/quote`, crypto as `<coin>-USD`, and are cached in `~/.cache/sketchybar/market-units.json` across restarts.
  That endpoint wants the crumb of Yahoo's session: a cookie from `fc.yahoo.com`, which answers 404 and sets it anyway, then `v1/test/getcrumb`.
  Units are `marketCap` over `regularMarketPrice`, not `sharesOutstanding`, which counts one share class only: GOOG's leaves out GOOGL.
  A market without units drops out of its side's figure; with none at all the figure falls back to a plain average.
- Stocks go quiet when the market closes, so silence cannot tell a dead socket from a weekend. The Yahoo connection also subscribes `BTC-USD` as a heartbeat and does not show it.
  The subscription is re-sent every 15 seconds, as yfinance does.
- A source counts as down after 15 seconds of silence for Binance and 30 for Yahoo, measured on the wall clock. The wall clock runs through sleep, so prices turn grey on wake without the `system_woke` handling the gas item needs, and the watcher reconnects.

## Compact system widgets

Battery and volume keep only their state icon in the bar.
Clicking either icon opens its popup.
The volume popup is a single slider: it reports the level and sets it where you click.
Sketchybar delivers a slider click in `PERCENTAGE`, not inside `INFO`, and reports nothing during a drag.
Subscribe the slider to `mouse.scrolled` as well, because the wheel is what gives continuous feedback.
The volume popup queries macOS separately so muting does not erase the configured percentage.
All popup items use `popup.lua`, which closes the previous popup before opening another.
Battery color stays neutral normally and turns yellow or red when low.
Charging needs no colour of its own: the glyph already carries the bolt.

GitHub, Anthropic, and OpenAI status items stay hidden while healthy and show only their severity-colored icon during an incident.
Clicking an incident icon opens the affected component names, colored by severity.
Clicking a component opens the corresponding provider status page.
Poll each provider every minute while healthy and every 15 seconds during an incident.

## AI usage limits

`items/ai_usage.lua` shows one percentage per account of Claude, Codex and Antigravity: its most used window.
Each agent's accounts are in order of plan, the most expensive first; that one has the coloured icon, the others a grey one.
`PLANS` in `ai-usage.py` holds the order. A plan missing from it counts as the cheapest.
The bar has four slots per agent, created at startup, because an item added later would land left of the whole group.
Percentages turn yellow at 75% and red at 90%, and round up.
The popup names each account by its email and has every window, with its reset instant, and the limit resets left with their expiry. Clicking a row opens the provider's usage page.
The popup hangs from `usage`, an empty item at the right edge, because Sketchybar draws no popup for an item it does not draw and every agent's item can hide.

`ai-usage` lives under `home/packages/shell/scripts/`.
A LaunchAgent in `home/mac/sketchybar.nix` runs `ai-usage watch`, which writes `~/.cache/sketchybar/ai-usage.json` and triggers `ai_usage`.
It keeps one section per agent and account, and drops an account after 30 days without news.

- Claude's limits come only from its sessions: the usage endpoint allows about one call an hour, and Claude Code spends it.
  On every machine, Claude Code's `statusLine` command is `ai-usage claude`, which publishes the limits Claude Code hands it to the `ai-usage` topic of `ntfy.samirettali.com`. The status line prints nothing.
- An idle session runs the status line again with the limits of its last response, and the payload has no time for them.
  The message carries the time of that response: limits older than 5 minutes are not sent, and the newest message wins.
  A response just came when the session's `total_api_duration_ms` grew since the previous run. It counts subagents' responses, and `refreshInterval` runs the command every minute because nothing else does while only subagents work.
  On a session's first run the time is `prompt_cache.expires_at` minus its TTL, which follows the main conversation only.
- Codex and Antigravity limits belong to the account, so the Mac asks for its own every 5 minutes, through `codex app-server` and `agy -p /usage`.
  A machine with another Codex account sets `dotfiles.programs.codex-usage.enable`, whose timer runs `ai-usage codex`.
- ntfy replays the messages it kept on every connection. A machine publishes only when its limits change.
- The email and the plan come from `~/.claude.json` for Claude and from `account/read` for Codex.
  Antigravity's email is only in the CLI's log, so each poll writes one to a temporary directory; its plan is unknown.

The resets left:

- Claude's come from `cachedUsageUtilization` in `~/.claude.json`, Claude Code's copy of the usage endpoint's answer, under `cedar_ember.grants`. The copy changes only when Claude Code asks, as `/usage` does, so it can be days old. The messages carry its time apart from the windows'.
- Codex's come with its limits, in `rateLimitResetCredits`.
- Antigravity's are left out. `agy -p /usage` was not seen to return any, and the endpoint behind it, which has a `bankedResets` field, gives the Gemini limits only to a client that names itself as the CLI.

## Spacing and separators

The left side holds what comes and goes, plus Spotify; the right side holds what is always there.
On the built-in screen the right side has 788 points before the notch, so check a new or wider item there.

`separator.lua` adds a thin `|` between groups, and `items/init.lua` places one between the `require` calls.
The items that show only when something needs you (unread mail, pending agents, provider incidents) sit on the left after the front app, behind one separator from `alerts.lua`, and their popups open left-aligned.
Each reports its visibility with `alerts.show`, and the separator shows while any of them does.
Right-side items render in creation order, rightmost first, so the position follows from where the call sits.
Give the separator label an explicit width: Sketchybar sizes a label from the glyph's tight bounding box,
and the pipe's is two pixels wide, so without a width the character is clipped away entirely.

Every visible gap on the bar is 14 points, measured on ink rather than on item boxes.
Equal padding still looks unequal, because each glyph leaves a different amount of empty box around itself.
Balance a gap by trimming the padding of one neighbour, and check the result on a screenshot instead of guessing.
Digits stay one point apart even in a monospace font, which guarantees equal advance, not equal ink.

The same measure makes text move. Sketchybar sizes a label from its glyphs' ink (`kCTLineBoundsUseGlyphPathBounds` in `src/text.c`), so a ticking number changes its label's width and shifts every item beside it, and leading or trailing spaces add nothing.
Give such a label an explicit width from `mono.lua`, which counts characters at the font's 8.4-point advance: the clock, the market prices and the popup's columns all use it.

## SbarLua callbacks

Keep SbarLua hotloading disabled.
Sketchybar starts a new Lua event loop on every hotload without stopping the old one, so click callbacks accumulate and toggle popups repeatedly.
The Home Manager file hook restarts the LaunchAgent after configuration changes instead.

`sbar.exec` passes decoded JSON to its callback as a Lua table.
It passes plain command output as a string.
Handle both types.
Calling `cjson.decode` unconditionally raises silently inside the callback and leaves the item stale.
