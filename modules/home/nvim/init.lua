vim.loader.enable()

for _, p in ipairs({
	"gzip",
	"tar",
	"tarPlugin",
	"zip",
	"zipPlugin",
	"getscript",
	"getscriptPlugin",
	"vimball",
	"vimballPlugin",
	"2html_plugin",
	"tohtml",
	"logiPat",
	"rrhelper",
	"netrw",
	"netrwPlugin",
	"netrwSettings",
	"netrwFileHandlers",
	"matchit",
	"tutor",
	"tutor_mode_plugin",
	"spellfile_plugin",
	"rplugin",
}) do
	vim.g["loaded_" .. p] = 1
end

vim.g.mapleader = " "
vim.g.maplocalleader = " "

local o = vim.opt
o.termguicolors = true
o.number = true
o.relativenumber = true
o.signcolumn = "yes" -- fixed width: no text jumping
o.cursorline = false
o.wrap = false
o.scrolloff = 8
o.sidescrolloff = 8
o.smoothscroll = false -- no animated scrolling
o.mouse = "a"
o.clipboard = "unnamedplus" -- wl-clipboard is installed
o.undofile = true
o.swapfile = false
o.ignorecase = true
o.smartcase = true
o.inccommand = "split"
o.splitright = true
o.splitbelow = true
o.expandtab = true
o.shiftwidth = 2
o.tabstop = 2
o.smartindent = true
o.updatetime = 250
o.timeoutlen = 300
o.synmaxcol = 300 -- don't highlight very long lines
o.laststatus = 3 -- one global statusline
o.showmode = false
o.pumheight = 12
o.confirm = true
o.shortmess:append("sIcW") -- no intro screen, fewer messages
o.fillchars = { eob = " " }
o.completeopt = "menu,menuone,noselect"
o.shada = "'100,<50,s10,h"

vim.cmd.colorscheme("moonfly")

local map = vim.keymap.set

local fzf
local function pick(name, opts)
	return function()
		if not fzf then
			fzf = require("fzf-lua")
			fzf.setup({
				"max-perf",
				winopts = { border = "single", preview = { border = "single" } },
				files = { file_icons = false, git_icons = false },
				grep = { file_icons = false, git_icons = false },
			})
		end
		fzf[name](opts)
	end
end
map("n", "<Esc>", "<cmd>nohlsearch<CR>")
map("n", "<leader>w", "<cmd>w<CR>", { desc = "Save" })
map("n", "<leader>q", "<cmd>q<CR>", { desc = "Quit" })
map({ "n", "v" }, "<leader>y", '"+y', { desc = "Yank to clipboard" })
map("n", "<C-h>", "<C-w>h")
map("n", "<C-j>", "<C-w>j")
map("n", "<C-k>", "<C-w>k")
map("n", "<C-l>", "<C-w>l")
map("n", "<S-h>", "<cmd>bprevious<CR>", { desc = "Prev buffer" })
map("n", "<S-l>", "<cmd>bnext<CR>", { desc = "Next buffer" })
map("n", "<leader>bd", "<cmd>bdelete<CR>", { desc = "Delete buffer" })
map("v", "<", "<gv")
map("v", ">", ">gv")
map("v", "J", ":m '>+1<CR>gv=gv", { silent = true })
map("v", "K", ":m '<-2<CR>gv=gv", { silent = true })
map("n", "<leader>cd", vim.diagnostic.open_float, { desc = "Line diagnostics" })

local au = vim.api.nvim_create_autocmd
local group = vim.api.nvim_create_augroup("user", { clear = true })

au("FileType", {
	group = group,
	callback = function(ev)
		local ok, stat = pcall(vim.uv.fs_stat, vim.api.nvim_buf_get_name(ev.buf))
		if ok and stat and stat.size > 1024 * 1024 then
			return
		end
		if pcall(vim.treesitter.start, ev.buf) then
			vim.bo[ev.buf].indentexpr = "nvim_treesitter#indent()"
		end
	end,
})

au("TextYankPost", {
	group = group,
	callback = function()
		vim.hl.on_yank({ timeout = 120 })
	end,
})

au("BufReadPost", {
	group = group,
	callback = function(ev)
		local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
		if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(ev.buf) then
			pcall(vim.api.nvim_win_set_cursor, 0, mark)
		end
	end,
})

vim.diagnostic.config({
	virtual_text = { spacing = 2, source = "if_many" },
	severity_sort = true,
	update_in_insert = false,
	float = { border = "single", source = true },
})

vim.lsp.config("*", { capabilities = require("blink.cmp").get_lsp_capabilities() })

vim.lsp.config("lua_ls", {
	settings = {
		Lua = {
			runtime = { version = "LuaJIT" },
			diagnostics = { globals = { "vim" } },
			workspace = { checkThirdParty = false, library = { vim.env.VIMRUNTIME } },
			telemetry = { enable = false },
		},
	},
})

vim.lsp.config("nixd", {
	settings = { nixd = { formatting = { command = { "nixfmt" } } } },
})

-- Python: use the project's virtualenv so its installed packages resolve.
local function python_path(root)
	for _, dir in ipairs({ root and (root .. "/.venv"), root and (root .. "/venv"), vim.env.VIRTUAL_ENV }) do
		if dir and vim.uv.fs_stat(dir .. "/bin/python") then
			return dir .. "/bin/python"
		end
	end
	return vim.fn.exepath("python3")
end

vim.lsp.config("basedpyright", {
	before_init = function(_, config)
		config.settings.python = vim.tbl_extend("force", config.settings.python or {}, {
			pythonPath = python_path(config.root_dir),
		})
		-- On an sshfs mount the venv's python can't run here, so point the
		-- analyzer at its site-packages directly to resolve the imports.
		local site = config.root_dir and vim.fn.glob(config.root_dir .. "/.venv/lib/python*/site-packages", false, true)
		if site and #site > 0 then
			local a = config.settings.basedpyright.analysis
			a.extraPaths = vim.list_extend(a.extraPaths or {}, site)
		end
	end,
	settings = {
		basedpyright = {
			disableOrganizeImports = true, -- ruff does imports
			analysis = {
				-- basedpyright's default ("recommended") flags nearly every untyped value.
				-- A project's pyproject.toml / pyrightconfig.json still overrides this.
				typeCheckingMode = "standard",
				autoImportCompletions = true,
				diagnosticMode = "openFilesOnly",
			},
		},
	},
})

vim.lsp.config("ruff", {
	init_options = {
		settings = {
			-- A project's ruff/pyproject config wins; these apply only without one.
			configurationPreference = "filesystemFirst",
			-- On top of ruff's defaults: pycodestyle warnings, import sorting,
			-- likely bugs, and outdated syntax.
			lint = { extendSelect = { "W", "I", "B", "UP" } },
		},
	},
})

vim.lsp.enable({
	"nixd",
	"lua_ls",
	"clangd",
	"basedpyright",
	"ruff",
	"vtsls",
	"tailwindcss",
	"html",
	"cssls",
	"jsonls",
	"eslint",
	"bashls",
	"marksman",
})

au("LspAttach", {
	group = group,
	callback = function(ev)
		local client = vim.lsp.get_client_by_id(ev.data.client_id)
		-- Let basedpyright handle hover; ruff does linting/formatting.
		if client and client.name == "ruff" then
			client.server_capabilities.hoverProvider = false
		end

		local function m(lhs, rhs, desc)
			map("n", lhs, rhs, { buffer = ev.buf, desc = desc })
		end
		-- 0.11 defaults already give: K, grn (rename), gra (action), grr, gri, gO
		m("gd", pick("lsp_definitions", { jump1 = true }), "Definition")
		m("gr", pick("lsp_references", { jump1 = true }), "References")
		m("gI", pick("lsp_implementations", { jump1 = true }), "Implementation")
		m("<leader>ca", vim.lsp.buf.code_action, "Code action")
		m("<leader>cr", vim.lsp.buf.rename, "Rename")
		m("<leader>ss", pick("lsp_document_symbols"), "Document symbols")
		m("<leader>sS", pick("lsp_live_workspace_symbols"), "Workspace symbols")
	end,
})

require("blink.cmp").setup({
	keymap = { preset = "super-tab", ["<CR>"] = { "accept", "fallback" } },
	appearance = { nerd_font_variant = "mono" },
	completion = {
		menu = { border = "none", draw = { treesitter = {} } },
		documentation = { auto_show = true, auto_show_delay_ms = 200 },
		ghost_text = { enabled = false }, -- ghost text is Copilot's job
		list = { selection = { preselect = true, auto_insert = false } },
	},
	signature = { enabled = true },
	sources = { default = { "lsp", "path", "snippets", "buffer" } },
	fuzzy = { implementation = "prefer_rust", prebuilt_binaries = { download = false } },
})

local function load_copilot()
	if vim.g.copilot_loaded then
		return
	end
	vim.g.copilot_loaded = true
	vim.cmd.packadd("copilot.lua")
	require("copilot").setup({
		server = { type = "binary", custom_server_filepath = vim.g.copilot_server },
		panel = { enabled = false },
		suggestion = {
			enabled = true,
			auto_trigger = true,
			debounce = 75,
			keymap = {
				accept = "<M-l>",
				accept_word = "<M-w>",
				accept_line = "<M-j>",
				next = "<M-]>",
				prev = "<M-[>",
				dismiss = "<C-]>",
			},
		},
		filetypes = { markdown = true, gitcommit = true, yaml = true, ["*"] = true },
	})
end
-- Off by default: never started automatically, only by <leader>uc or :Copilot.
map("n", "<leader>uc", function()
	local client = vim.g.copilot_loaded and require("copilot.client")
	if client and not client.is_disabled() then
		require("copilot.command").disable()
		vim.notify("Copilot: off")
		return
	end
	if client then
		require("copilot.command").enable()
	else
		load_copilot()
		client = require("copilot.client")
	end
	-- Enabling only attaches the current buffer, so attach the other open ones.
	vim.schedule(function()
		for _, buf in ipairs(vim.api.nvim_list_bufs()) do
			if vim.api.nvim_buf_is_loaded(buf) and vim.bo[buf].buflisted then
				vim.api.nvim_buf_call(buf, client.buf_attach)
			end
		end
	end)
	vim.notify("Copilot: on (first time: :Copilot auth)")
end, { desc = "Toggle Copilot" })
au("CmdUndefined", { group = group, pattern = "Copilot", callback = load_copilot })

require("conform").setup({
	formatters_by_ft = {
		nix = { "nixfmt" },
		lua = { "stylua" },
		python = { "ruff_organize_imports", "ruff_format" },
		c = { "clang_format" },
		cpp = { "clang_format" },
		sh = { "shfmt" },
		bash = { "shfmt" },
		javascript = { "prettierd" },
		javascriptreact = { "prettierd" },
		typescript = { "prettierd" },
		typescriptreact = { "prettierd" },
		json = { "prettierd" },
		css = { "prettierd" },
		html = { "prettierd" },
		markdown = { "prettierd" },
		yaml = { "prettierd" },
	},
	format_on_save = function(buf)
		if vim.g.autoformat == false or vim.b[buf].autoformat == false then
			return
		end
		return { timeout_ms = 1000, lsp_format = "fallback" }
	end,
})
map({ "n", "v" }, "<leader>cf", function()
	require("conform").format({ lsp_format = "fallback" })
end, { desc = "Format" })
map("n", "<leader>uf", function()
	vim.g.autoformat = vim.g.autoformat == false
	vim.notify("Format on save: " .. (vim.g.autoformat and "on" or "off"))
end, { desc = "Toggle format on save" })

map("n", "<leader>uh", function()
	vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled())
end, { desc = "Toggle inlay hints" })

-- Debugger (Python via debugpy). Loaded on first use.
local function dap()
	if not vim.g.dap_loaded then
		vim.g.dap_loaded = true
		for _, p in ipairs({ "nvim-dap", "nvim-dap-python", "nvim-dap-view" }) do
			vim.cmd.packadd(p)
		end
		-- debugpy runs from Nix; the program runs in the project's .venv if found.
		require("dap-python").setup(vim.g.debugpy_python)
		require("dap-view").setup({})
		local d = require("dap")
		d.listeners.before.attach.dapview = function()
			require("dap-view").open()
		end
		d.listeners.before.launch.dapview = function()
			require("dap-view").open()
		end
		d.listeners.before.event_terminated.dapview = function()
			require("dap-view").close()
		end
		d.listeners.before.event_exited.dapview = function()
			require("dap-view").close()
		end
	end
	return require("dap")
end
local function d(lhs, fn, desc)
	map("n", lhs, fn, { desc = desc })
end
d("<leader>db", function() dap().toggle_breakpoint() end, "Toggle breakpoint")
d("<leader>dB", function() dap().set_breakpoint(vim.fn.input("Condition: ")) end, "Conditional breakpoint")
d("<leader>dc", function() dap().continue() end, "Start / continue")
d("<leader>do", function() dap().step_over() end, "Step over")
d("<leader>di", function() dap().step_into() end, "Step into")
d("<leader>dO", function() dap().step_out() end, "Step out")
d("<leader>dr", function() dap().run_to_cursor() end, "Run to cursor")
d("<leader>dq", function() dap().terminate() end, "Stop")
d("<leader>du", function() dap() require("dap-view").toggle() end, "Toggle debug view")
d("<leader>dt", function() dap() require("dap-python").test_method() end, "Debug test (pytest)")

map("n", "<leader><space>", pick("files"), { desc = "Find files" })
map("n", "<leader>ff", pick("files"), { desc = "Find files" })
map("n", "<leader>fr", pick("oldfiles"), { desc = "Recent files" })
map("n", "<leader>fb", pick("buffers"), { desc = "Buffers" })
map("n", "<leader>/", pick("live_grep"), { desc = "Grep" })
map("n", "<leader>sw", pick("grep_cword"), { desc = "Grep word" })
map("n", "<leader>sh", pick("helptags"), { desc = "Help" })
map("n", "<leader>sk", pick("keymaps"), { desc = "Keymaps" })
map("n", "<leader>sd", pick("diagnostics_document"), { desc = "Diagnostics" })
map("n", "<leader>sD", pick("diagnostics_workspace"), { desc = "Workspace diagnostics" })
map("n", "<leader>sr", pick("resume"), { desc = "Resume picker" })
map("n", "<leader>gs", pick("git_status"), { desc = "Git status" })
map("n", "<leader>gc", pick("git_commits"), { desc = "Git commits" })

require("oil").setup({
	default_file_explorer = true,
	columns = {}, -- no icons
	view_options = { show_hidden = true },
	skip_confirm_for_simple_edits = true,
})
map("n", "-", "<cmd>Oil<CR>", { desc = "Parent directory" })

local bar = { text = "┃" }
local bars = {
	add = bar,
	change = bar,
	delete = bar,
	topdelete = bar,
	changedelete = bar,
	untracked = bar,
}
local function git_hl()
	local ok, m = pcall(require, "moonfly")
	if not ok then
		return
	end
	local p, hl = m.palette, vim.api.nvim_set_hl
	hl(0, "GitSignsAdd", { fg = p.green })
	hl(0, "GitSignsUntracked", { fg = p.green })
	hl(0, "GitSignsChange", { fg = p.orange })
	hl(0, "GitSignsChangedelete", { fg = p.orange })
	hl(0, "GitSignsDelete", { fg = p.red })
	hl(0, "GitSignsTopdelete", { fg = p.red })
	-- Staged hunks: same colours, dimmer.
	hl(0, "GitSignsStagedAdd", { fg = p.emerald })
	hl(0, "GitSignsStagedChange", { fg = p.cinnamon })
	hl(0, "GitSignsStagedChangedelete", { fg = p.cinnamon })
	hl(0, "GitSignsStagedDelete", { fg = p.crimson })
	hl(0, "GitSignsStagedTopdelete", { fg = p.crimson })
end
git_hl()
au("ColorScheme", { group = group, callback = git_hl })

require("gitsigns").setup({
	signs = bars,
	signs_staged = bars,
	on_attach = function(buf)
		local gs = require("gitsigns")
		local function m(mode, lhs, rhs, desc)
			map(mode, lhs, rhs, { buffer = buf, desc = desc })
		end
		m("n", "]h", function()
			gs.nav_hunk("next")
		end, "Next hunk")
		m("n", "[h", function()
			gs.nav_hunk("prev")
		end, "Prev hunk")
		m("n", "<leader>hs", gs.stage_hunk, "Stage hunk")
		m("n", "<leader>hr", gs.reset_hunk, "Reset hunk")
		m("n", "<leader>hp", gs.preview_hunk_inline, "Preview hunk")
		m("n", "<leader>hb", function()
			gs.blame_line({ full = true })
		end, "Blame line")
	end,
})

require("mini.pairs").setup()
require("mini.surround").setup({
	mappings = {
		add = "gsa",
		delete = "gsd",
		replace = "gsr",
		find = "gsf",
		find_left = "gsF",
		highlight = "gsh",
		update_n_lines = "gsn",
	},
})
require("mini.ai").setup({ n_lines = 300 })

require("flash").setup({ modes = { search = { enabled = false }, char = { enabled = false } } })
map({ "n", "x", "o" }, "s", function()
	require("flash").jump()
end, { desc = "Flash" })
map({ "n", "x", "o" }, "S", function()
	require("flash").treesitter()
end, { desc = "Flash treesitter" })

require("which-key").setup({
	preset = "helix",
	delay = 300,
	icons = { mappings = false },
	spec = {
		{ "<leader>b", group = "buffer" },
		{ "<leader>c", group = "code" },
		{ "<leader>d", group = "debug" },
		{ "<leader>f", group = "find" },
		{ "<leader>g", group = "git" },
		{ "<leader>h", group = "hunk" },
		{ "<leader>s", group = "search" },
		{ "<leader>u", group = "toggle" },
		{ "gs", group = "surround" },
	},
})
