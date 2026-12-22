-- The server settings live in nix (dotfiles.lspSettings in
-- home/packages/dev/rust.nix), shared with Zed.
local ok, settings = pcall(require, "lsp-settings")

return {
	settings = {
		["rust-analyzer"] = ok and settings["rust-analyzer"] or nil,
	},
}
