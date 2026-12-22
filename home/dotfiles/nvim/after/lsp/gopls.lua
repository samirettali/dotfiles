local ignored = {
	"ST1005", -- error strings should not be capitalized
	"ST1003", -- method ... should be ...
	"any", -- interface{} can be replaced with any
	"shadow",
}

local ok, settings = pcall(require, "lsp-settings")

return {
	-- The server settings live in nix (dotfiles.lspSettings in
	-- home/packages/dev/go.nix), shared with Zed.
	settings = {
		gopls = ok and settings.gopls or nil,
	},
	on_attach = function(_, bufnr)
		-- Lenses run a test, go generate or go mod tidy through the built-in grx.
		vim.lsp.codelens.enable(true, { bufnr = bufnr })
	end,
	handlers = {
		["textDocument/publishDiagnostics"] = function(err, result, ctx)
			local uri = result.uri or ""

			if uri:match("%.gen%.go$") then
				result.diagnostics = vim.tbl_filter(function(d)
					return not vim.tbl_contains(ignored, d.source)
				end, result.diagnostics)
			end

			vim.lsp.diagnostic.on_publish_diagnostics(err, result, ctx)
		end,
	},
}
