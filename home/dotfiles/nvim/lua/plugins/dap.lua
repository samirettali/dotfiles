-- Installed but not loaded: together they take 6 to 10ms on every start.
vim.pack.add({
	"https://github.com/mfussenegger/nvim-dap",
	"https://github.com/leoluz/nvim-dap-go",
	"https://github.com/mfussenegger/nvim-dap-python",
	"https://github.com/igorlfs/nvim-dap-view",
	"https://github.com/Weissle/persistent-breakpoints.nvim",
}, { load = function() end })

local function setup()
	for _, plugin in ipairs({
		"nvim-dap",
		"nvim-dap-go",
		"nvim-dap-python",
		"nvim-dap-view",
		"persistent-breakpoints.nvim",
	}) do
		vim.cmd.packadd(plugin)
	end

	local dap = require("dap")

	require("dap-view").setup({
		auto_toggle = true,
		winbar = { default_section = "scopes", controls = { enabled = true } },
		windows = { terminal = { hide = { "go" } } },
	})
	-- The panel opens just before these two, on the last section used. show_view
	-- can move the cursor into the panel, so this puts the cursor back.
	for _, request in ipairs({ "launch", "attach" }) do
		dap.listeners.after[request]["open-on-scopes"] = function()
			local window = vim.api.nvim_get_current_win()
			require("dap-view").show_view("scopes")
			vim.api.nvim_set_current_win(window)
		end
	end

	require("dap-go").setup()

	local python = require("dap-python")
	-- uv downloads debugpy the first time, so nothing has to install it.
	python.setup("uv")
	local python_adapter = dap.adapters.python
	dap.adapters.python = function(callback, config)
		python_adapter(function(adapter)
			if adapter.type == "executable" then
				-- Otherwise uv writes .venv and uv.lock into the project.
				table.insert(adapter.args, 2, "--no-project")
			end
			callback(adapter)
		end, config)
	end
	dap.adapters.debugpy = dap.adapters.python

	-- The default misses a project that has pytest only as a dependency.
	python.test_runner = function()
		local files = vim.fs.find(
			{ "pytest.ini", "manage.py", "pyproject.toml" },
			{ upward = true, path = vim.fn.expand("%:p:h"), limit = math.huge }
		)
		for _, file in ipairs(files) do
			local name = vim.fs.basename(file)
			if name == "manage.py" then
				return "django"
			elseif name == "pytest.ini" or table.concat(vim.fn.readfile(file), "\n"):find("pytest", 1, true) then
				return "pytest"
			end
		end
		return "unittest"
	end

	local debug_rust_test

	-- The work Mac has no Rust.
	if vim.fn.executable("cargo") == 1 and vim.fn.executable("lldb-dap") == 1 then
		local building = false
		local directory

		---Builds with cargo, then fills in the executable to debug.
		local function build(config, on_config)
			if building then
				vim.notify("cargo is already building", vim.log.levels.WARN)
				return
			end
			-- A rerun can start from the dap-view panel or from the source of a library
			-- the program stepped into. Both keep the directory of the last build.
			local current = vim.fn.expand("%:p:h")
			local cargo_home = vim.env.CARGO_HOME or vim.fs.normalize("~/.cargo")
			if
				vim.bo.filetype == "rust"
				and vim.fn.filewritable(current) == 2 -- a directory; the standard library is read-only
				and not vim.startswith(current, cargo_home .. "/")
			then
				directory = current
			end

			local testing = config.cargo[1] == "test"
			local command = vim.list_extend({ "cargo" }, config.cargo)
			vim.notify(table.concat(command, " "))
			table.insert(command, "--message-format=json-render-diagnostics")

			vim.system(
				command,
				{ text = true, cwd = directory },
				vim.schedule_wrap(function(result)
					building = false
					if result.code ~= 0 then
						vim.notify(result.stderr, vim.log.levels.ERROR)
						return
					end

					local artifacts = {}
					for line in vim.gsplit(result.stdout, "\n", { trimempty = true }) do
						local ok, message = pcall(vim.json.decode, line, { luanil = { object = true } })
						-- `cargo test` also builds the normal binaries and the examples.
						if ok and message.executable and message.profile.test == testing then
							table.insert(artifacts, message)
						end
					end
					if #artifacts == 0 then
						vim.notify("cargo built nothing to debug", vim.log.levels.WARN)
						return
					end

					require("dap.ui").pick_if_many(artifacts, "Executable: ", function(artifact)
						return artifact.target.kind[1] .. " " .. artifact.target.name
					end, function(artifact)
						if not artifact then
							return
						end
						local sysroot =
							vim.trim(vim.system({ "rustc", "--print", "sysroot" }, { text = true }):wait().stdout)
						on_config(vim.tbl_extend("force", config, {
							program = artifact.executable,
							-- Where `cargo test` and `cargo run` start it.
							cwd = testing and vim.fs.dirname(artifact.manifest_path) or vim.fn.getcwd(),
							-- What rust-lldb loads, so that String, Vec and Option show their values.
							initCommands = {
								("command script import '%s/lib/rustlib/etc/lldb_lookup.py'"):format(sysroot),
							},
						}))
					end)
				end)
			)
			-- Set last: vim.system throws when it cannot start cargo.
			building = true
		end

		dap.adapters.cargo = { type = "executable", command = "lldb-dap", enrich_config = build }
		-- For the `lldb` entries of a project's launch.json.
		dap.adapters.lldb = { type = "executable", command = "lldb-dap" }
		dap.configurations.rust = {
			{ type = "cargo", request = "launch", name = "Debug", cargo = { "build" } },
			{ type = "cargo", request = "launch", name = "Debug tests", cargo = { "test", "--no-run" } },
		}
		-- lldb-dap restarts a rebuilt program with the old breakpoints. Without this
		-- capability nvim-dap ends the session and starts a new one.
		dap.listeners.after.event_capabilities["rust-restart"] = function(session)
			if session.config.type == "cargo" then
				session.capabilities.supportsRestartRequest = false
			end
		end

		-- rust-analyzer knows which binary holds the test and its full name.
		debug_rust_test = function()
			local client = vim.lsp.get_clients({ bufnr = 0, name = "rust_analyzer" })[1]
			if not client then
				vim.notify("rust-analyzer is not running in this buffer", vim.log.levels.WARN)
				return
			end
			local params = vim.lsp.util.make_position_params(0, client.offset_encoding)
			client:request("experimental/runnables", params, function(err, runnables)
				if err then
					vim.notify("rust-analyzer: " .. err.message, vim.log.levels.ERROR)
					return
				end
				for _, runnable in ipairs(runnables or {}) do
					if vim.startswith(runnable.label, "test ") then
						dap.run({
							type = "cargo",
							request = "launch",
							-- The same for every test, so that a second one replaces the open session.
							name = "Debug test",
							cargo = vim.list_extend({ "test", "--no-run" }, vim.list_slice(runnable.args.cargoArgs, 2)),
							args = runnable.args.executableArgs,
						})
						return
					end
				end
				vim.notify("No test under the cursor, or rust-analyzer is still loading", vim.log.levels.WARN)
			end)
		end
	end

	local breakpoints = require("dap.breakpoints")
	require("persistent-breakpoints").setup({
		load_breakpoints_event = "BufReadPost",
		-- In a buffer that is not read yet, as after a session is restored, every
		-- breakpoint lands on line 1. Without it, BufReadPost loads it again.
		on_load_breakpoint = function(_, buf)
			if not vim.api.nvim_buf_is_loaded(buf) then
				breakpoints.remove(buf, 1)
			end
		end,
	})
	local saved = require("persistent-breakpoints.api")
	-- The buffer that triggered this setup is already read.
	saved.load_breakpoints()

	-- Edits move the breakpoints, and the plugin saves them only when they change.
	vim.api.nvim_create_autocmd("BufWritePost", {
		group = vim.api.nvim_create_augroup("dap_save_breakpoints", { clear = true }),
		callback = function(args)
			local file = vim.api.nvim_buf_get_name(args.buf)
			if breakpoints.get()[args.buf] or require("persistent-breakpoints.inmemory").bps[file] then
				vim.api.nvim_buf_call(args.buf, saved.breakpoints_changed_in_current_buffer)
			end
		end,
	})

	vim.keymap.set("n", "<leader>tb", saved.toggle_breakpoint, { desc = "DAP: toggle breakpoint" })
	vim.keymap.set("n", "<leader>tB", function()
		vim.ui.input({ prompt = "Breakpoint condition: " }, function(condition)
			if condition then
				dap.set_breakpoint(condition)
				saved.breakpoints_changed_in_current_buffer()
			end
		end)
	end, { desc = "DAP: set conditional breakpoint" })
	vim.keymap.set("n", "<leader>dc", dap.continue, { desc = "DAP: start, or continue to the next breakpoint" })
	vim.keymap.set("n", "<leader>gc", dap.run_to_cursor, { desc = "DAP: run to cursor" })
	vim.keymap.set({ "n", "x" }, "<leader>dk", function()
		require("dap-view").hover()
	end, { desc = "DAP: show the value under the cursor" })
	vim.keymap.set({ "n", "x" }, "<leader>dw", function()
		require("dap-view").add_expr()
	end, { desc = "DAP: watch the expression under the cursor" })
	vim.keymap.set("n", "<leader>dv", function()
		require("dap-view").virtual_text_toggle()
	end, { desc = "DAP: toggle the values next to the code" })
	vim.keymap.set("n", "<leader>dd", function()
		if vim.bo.filetype == "go" then
			require("dap-go").debug_test()
		elseif vim.bo.filetype == "python" then
			require("dap-python").test_method()
		elseif vim.bo.filetype == "rust" and debug_rust_test then
			debug_rust_test()
		end
	end, { desc = "DAP: debug test" })

	local step_keys = {
		["<Right>"] = { dap.step_over, "DAP: step over" },
		["<Down>"] = { dap.step_into, "DAP: step into" },
		["<Up>"] = { dap.step_out, "DAP: step out" },
	}

	-- The arrows step only while a session is open. A crashed adapter closes its
	-- session where keymaps cannot change, so this waits for the main loop.
	local mapped = false
	dap.listeners.on_session["step-keys"] = vim.schedule_wrap(function()
		local open = dap.session() ~= nil
		if open == mapped then
			return
		end
		mapped = open
		for key, step in pairs(step_keys) do
			if open then
				vim.keymap.set("n", key, step[1], { desc = step[2] })
			else
				vim.keymap.del("n", key)
			end
		end
	end)
end

vim.api.nvim_create_autocmd("FileType", {
	-- flutter-tools, on the work Mac, debugs only if it finds nvim-dap.
	pattern = { "dart", "go", "python", "rust" },
	callback = function(args)
		-- `once` would run this once per pattern.
		vim.api.nvim_del_autocmd(args.id)
		setup()
	end,
})
