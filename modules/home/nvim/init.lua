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
o.wrap = false -- <leader>uw toggles it
o.linebreak = true -- when wrapped: break at word boundaries
o.breakindent = true -- and keep the indent on continuation lines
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

-- Peek: a float with the first lines of the definition under the cursor,
-- titled with where it lives. Press again to enter it; <CR> in it jumps there,
-- q closes it.
local function peek_definition()
	local win = vim.api.nvim_get_current_win()
	vim.lsp.buf_request_all(0, "textDocument/definition", function(client)
		return vim.lsp.util.make_position_params(win, client.offset_encoding)
	end, function(results)
		local loc
		for _, r in pairs(results) do
			if r.result and not vim.tbl_isempty(r.result) then
				loc = vim.islist(r.result) and r.result[1] or r.result
				break
			end
		end
		if not loc then
			vim.notify("No definition found")
			return
		end
		local fname = vim.uri_to_fname(loc.targetUri or loc.uri)
		local range = loc.targetRange or loc.range
		local target = (loc.targetSelectionRange or range).start
		local max = 20
		local first = range.start.line
		local last = range["end"].line > first and math.min(range["end"].line, first + max - 1) or first + max - 1

		local lines = {}
		local b = vim.fn.bufnr(fname)
		if b ~= -1 and vim.api.nvim_buf_is_loaded(b) then
			lines = vim.api.nvim_buf_get_lines(b, first, last + 1, false)
		else
			local f = io.open(fname)
			if not f then
				return
			end
			local i = 0
			for line in f:lines() do
				if i > last then
					break
				end
				if i >= first then
					lines[#lines + 1] = line
				end
				i = i + 1
			end
			f:close()
		end
		-- Strip the shared indent so methods don't float off to the right.
		local indent = math.huge
		for _, l in ipairs(lines) do
			if l:find("%S") then
				indent = math.min(indent, #l:match("^%s*"))
			end
		end
		if indent ~= math.huge and indent > 0 then
			for i, l in ipairs(lines) do
				lines[i] = l:sub(indent + 1)
			end
		end

		local fbuf, fwin = vim.lsp.util.open_floating_preview(lines, "", {
			border = "single",
			title = (" %s:%d "):format(vim.fn.fnamemodify(fname, ":~:."), target.line + 1),
			focus_id = "peek_definition",
			wrap = false,
			max_width = math.floor(vim.o.columns * 0.7),
			max_height = max,
		})
		local lang = vim.treesitter.language.get_lang(vim.filetype.match({ filename = fname }) or "")
		if lang then
			pcall(vim.treesitter.start, fbuf, lang)
		end
		vim.keymap.set("n", "<CR>", function()
			pcall(vim.api.nvim_win_close, fwin, true)
			if vim.api.nvim_win_is_valid(win) then
				vim.api.nvim_set_current_win(win)
			end
			vim.cmd("normal! m'")
			vim.cmd.edit(vim.fn.fnameescape(fname))
			pcall(vim.api.nvim_win_set_cursor, 0, { target.line + 1, target.character })
			vim.cmd("normal! zz")
		end, { buffer = fbuf, desc = "Go to definition" })
	end)
end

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
		m("gp", peek_definition, "Peek definition")
		m("gr", pick("lsp_references", { jump1 = true }), "References")
		m("gI", pick("lsp_implementations", { jump1 = true }), "Implementation")
		m("<leader>ca", vim.lsp.buf.code_action, "Code action")
		m("<leader>cr", vim.lsp.buf.rename, "Rename")
		m("<leader>ss", pick("lsp_document_symbols"), "Document symbols")
		m("<leader>sS", pick("lsp_live_workspace_symbols"), "Workspace symbols")
	end,
})

require("blink.cmp").setup({
	-- No completion popups while renaming files in the explorer.
	enabled = function()
		return vim.bo.buftype ~= "prompt" and vim.bo.filetype ~= "fyler_finder"
	end,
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

map("n", "<leader>uw", function()
	vim.wo.wrap = not vim.wo.wrap
	vim.notify("Word wrap: " .. (vim.wo.wrap and "on" or "off"))
end, { desc = "Toggle word wrap" })
-- With wrap on, j/k move by screen line; with a count (5j) they still move by real lines.
map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", { expr = true, silent = true })
map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", { expr = true, silent = true })

-- Typing jk quickly goes back to normal mode from insert, visual, select,
-- command-line and terminal mode. The j appears at once and is removed if k
-- follows within 200ms, so typing j never lags. In visual mode this replaces
-- the gj/gk mappings above (only matters with wrap on).
require("better_escape").setup({
	timeout = 200,
	default_mappings = false,
	mappings = {
		i = { j = { k = "<Esc>" } },
		c = { j = { k = "<C-c>" } }, -- cancels the command line
		t = { j = { k = "<C-\\><C-n>" } },
		v = { j = { k = "<Esc>" } },
		s = { j = { k = "<Esc>" } },
	},
})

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

-- File explorer: a tree docked on the left, edited like a buffer (oil-style).
-- Edit a name to rename, dd to delete, o for a new file (end it with / for a
-- folder), yy/p to copy, dd/p to move; :w applies. Deletes are permanent
-- (after a y/n prompt): fyler's trash extension fails across filesystems.
require("mini.icons").setup()
local fyler = require("fyler")
fyler.setup({
	kind = "split_left_most",
	kind_presets = { split_left_most = { width = 32 } },
	integrations = { icon = "mini_icons" },
	extensions = {
		git = { enabled = true }, -- status markers next to names
		watcher = { enabled = true }, -- refresh on outside changes
	},
	ui = {
		indent_guides = true,
		hidden_items = { switches = {}, always_hidden = { "/%.git$" } }, -- dotfiles shown, like VS Code
	},
	auto_confirm_simple_mutation = true, -- renames/new files apply on :w; deletes still ask
	win_opts = { cursorline = true },
})

local function explorer_win()
	for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		if vim.bo[vim.api.nvim_win_get_buf(w)].filetype == "fyler_finder" then
			return w
		end
	end
end
-- Jump into the explorer (opening it if needed), or from it back to the file.
local function explorer_focus()
	local w = explorer_win()
	if not w then
		fyler.open()
	elseif w ~= vim.api.nvim_get_current_win() then
		vim.api.nvim_set_current_win(w)
	else
		vim.cmd.wincmd("p")
		if vim.api.nvim_get_current_win() == w then
			vim.cmd.wincmd("l")
		end
	end
end
map("n", "<leader>e", explorer_focus, { desc = "Explorer <-> file" })
map("n", "<leader>E", function()
	fyler.toggle()
end, { desc = "Show/hide explorer" })
map("n", "-", function()
	fyler.open()
end, { desc = "Explorer (reveal file)" })

au("VimEnter", {
	group = group,
	once = true,
	callback = function()
		local arg = vim.fn.argv(0)
		if vim.fn.argc() == 1 and vim.fn.isdirectory(arg) == 1 then
			vim.fn.chdir(arg) -- fyler opens the tree itself for `nvim <dir>`
			return
		end
		local buf = vim.api.nvim_get_current_buf()
		local name = vim.api.nvim_buf_get_name(buf)
		-- Not when nvim is a one-off editor for another tool (git commit,
		-- Ctrl-X Ctrl-E, crontab, sudoedit, stdin, diffs).
		if
			vim.o.diff
			or vim.fn.argc() > 1
			or vim.bo[buf].buftype ~= ""
			or vim.bo[buf].modified
			or vim.bo[buf].filetype:match("^git")
			or name:match("^/tmp/")
			or name:match("^/run/")
			or name:match("^/var/tmp/")
		then
			return
		end
		fyler.open()
		vim.cmd.wincmd("p")
	end,
})

-- :q on the last real window quits nvim instead of leaving the explorer alone.
au("QuitPre", {
	group = group,
	callback = function()
		if vim.bo.filetype == "fyler_finder" then
			return
		end
		local cur = vim.api.nvim_get_current_win()
		for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
			if
				w ~= cur
				and vim.api.nvim_win_get_config(w).relative == ""
				and vim.bo[vim.api.nvim_win_get_buf(w)].filetype ~= "fyler_finder"
			then
				return
			end
		end
		fyler.close()
	end,
})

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
