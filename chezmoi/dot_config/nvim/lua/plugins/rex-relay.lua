-- Rex does not put its CLI on PATH, and the plugin calls it by name.
if vim.env.REX_BIN_DIR then
	vim.env.PATH = vim.env.REX_BIN_DIR .. ":" .. vim.env.PATH
end

vim.pack.add({ "https://github.com/crierr/rex-relay.nvim" })

require("rex-relay").setup()
