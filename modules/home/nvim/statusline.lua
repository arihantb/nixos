local api, fn = vim.api, vim.fn

local icon = {
	branch = "\u{E725}",
	added = "\u{F067}", -- nf-fa-plus
	modified = "\u{F444}", -- nf-oct-dot_fill
	removed = "\u{F068}", -- nf-fa-minus
	lock = "\u{F033E}",
	error = "\u{EA87}",
	warn = "\u{EA6C}",
	info = "\u{F449}",
	hint = "\u{F0336}",
	words = "\u{F022D}",
	line = "\u{E0A1}",
	col = "\u{E0A3}",
	tab = "\u{F0312}",
	space = "\u{F1050}",
	buf = "\u{EAE9}",
	win = "\u{EB7F}",
	lsp = "\u{F085}",
}

local modes = {
	n = { "N", "Blue" },
	no = { "O-PENDING", "Blue" },
	nt = { "N", "Blue" },
	i = { "I", "Emerald" },
	ic = { "I", "Emerald" },
	ix = { "I", "Emerald" },
	v = { "V", "Purple" },
	vs = { "V", "Purple" },
	V = { "V-LINE", "Purple" },
	Vs = { "V-LINE", "Purple" },
	["\22"] = { "V-BLOCK", "Purple" },
	["\22s"] = { "V-BLOCK", "Purple" },
	s = { "SELECT", "Purple" },
	S = { "S-LINE", "Purple" },
	["\19"] = { "S-BLOCK", "Purple" },
	R = { "R", "Crimson" },
	Rc = { "REPLACE", "Crimson" },
	Rx = { "REPLACE", "Crimson" },
	Rv = { "V-REPLACE", "Crimson" },
	r = { "REPLACE", "Crimson" },
	rm = { "MORE", "Yellow" },
	["r?"] = { "CONFIRM", "Yellow" },
	c = { "C", "Yellow" },
	cv = { "EX", "Yellow" },
	ce = { "EX", "Yellow" },
	["!"] = { "SHELL", "Turquoise" },
	t = { "TERMINAL", "Turquoise" },
}

local function set_hl()
	local ok, m = pcall(require, "moonfly")
	if not ok then
		return
	end
	local p = m.palette
	local bg = p.grey16
	local hl = function(name, spec)
		api.nvim_set_hl(0, name, spec)
	end
	hl("StatusLine", { bg = bg, fg = p.white })
	hl("SlBlue", { bg = p.blue, fg = p.grey11, bold = true }) -- branch + encoding
	hl("SlText", { bg = bg, fg = p.white })
	hl("SlDim", { bg = bg, fg = p.grey62 })
	hl("SlAdd", { bg = bg, fg = p.green }) -- same as gutter
	hl("SlChange", { bg = bg, fg = p.orange })
	hl("SlDelete", { bg = bg, fg = p.red })
	hl("SlError", { bg = bg, fg = p.red })
	hl("SlWarn", { bg = bg, fg = p.yellow })
	hl("SlInfo", { bg = bg, fg = p.sky })
	hl("SlHint", { bg = bg, fg = p.turquoise })
	hl("SlLock", { bg = bg, fg = p.red })
	hl("SlMix", { bg = p.red, fg = p.grey11, bold = true })
end
set_hl()

local function human_size(bytes)
	if bytes <= 0 then
		return ""
	end
	for _, u in ipairs({ "B", "K", "M", "G" }) do
		if bytes < 1024 then
			return (u == "B" and "%d%s" or "%.1f%s"):format(bytes, u)
		end
		bytes = bytes / 1024
	end
	return ("%.1fT"):format(bytes)
end

local function mixed_indent()
	if vim.bo.buftype ~= "" or api.nvim_buf_line_count(0) > 20000 then
		return ""
	end
	local space = fn.search([[\v^ +]], "nwc")
	local tab = fn.search([[\v^\t+]], "nwc")
	if space > 0 and tab > 0 then
		return "MIX:" .. math.min(space, tab)
	end
	local same = fn.search([[\v^(\t+ | +\t)]], "nwc")
	return same > 0 and ("MIX:" .. same) or ""
end

local function lsp_names(buf)
	local names = {}
	for _, c in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
		if c.name ~= "copilot" then
			names[#names + 1] = c.name
		end
	end
	return table.concat(names, ",")
end

local group = api.nvim_create_augroup("statusline", { clear = true })
api.nvim_create_autocmd("ColorScheme", { group = group, callback = set_hl })
api.nvim_create_autocmd({ "BufEnter", "BufWritePost", "InsertLeave", "TextChanged" }, {
	group = group,
	callback = function(ev)
		if not api.nvim_buf_is_valid(ev.buf) then
			return -- deleted by an earlier BufEnter (fyler replacing `nvim <dir>`)
		end
		if ev.event ~= "TextChanged" then
			vim.b[ev.buf].sl_size = human_size(fn.getfsize(api.nvim_buf_get_name(ev.buf)))
		end
		vim.b[ev.buf].sl_mix = mixed_indent()
	end,
})
api.nvim_create_autocmd({ "LspAttach", "LspDetach" }, {
	group = group,
	callback = function(ev)
		vim.schedule(function()
			if api.nvim_buf_is_valid(ev.buf) then
				vim.b[ev.buf].sl_lsp = lsp_names(ev.buf)
			end
			vim.cmd.redrawstatus()
		end)
	end,
})
api.nvim_create_autocmd("DiagnosticChanged", {
	group = group,
	callback = function()
		vim.cmd.redrawstatus()
	end,
})

local function esc(s)
	return (s:gsub("%%", "%%%%"))
end

local function diagnostics()
	local c = vim.diagnostic.count(0)
	local S = vim.diagnostic.severity
	local out = {}
	local function add(sev, hl, ic)
		if c[sev] then
			out[#out + 1] = ("%%#%s#%s %d"):format(hl, ic, c[sev])
		end
	end
	add(S.ERROR, "SlError", icon.error)
	add(S.WARN, "SlWarn", icon.warn)
	add(S.INFO, "SlInfo", icon.info)
	add(S.HINT, "SlHint", icon.hint)
	return #out > 0 and (table.concat(out, " ") .. " ") or ""
end

local function git_diff()
	local d = vim.b.gitsigns_status_dict
	if not d then
		return ""
	end
	local out = {}
	if (d.added or 0) > 0 then
		out[#out + 1] = "%#SlAdd#" .. icon.added .. " " .. d.added
	end
	if (d.changed or 0) > 0 then
		out[#out + 1] = "%#SlChange#" .. icon.modified .. " " .. d.changed
	end
	if (d.removed or 0) > 0 then
		out[#out + 1] = "%#SlDelete#" .. icon.removed .. " " .. d.removed
	end
	return #out > 0 and (" " .. table.concat(out, " ")) or ""
end

local function word_count()
	local m = api.nvim_get_mode().mode
	if not (m == "v" or m == "V" or m == "\22") then
		return ""
	end
	local chars = fn.wordcount().visual_chars
	return chars and ("%#SlText#" .. icon.words .. " " .. chars .. " ") or ""
end

function _G.Statusline()
	local b = vim.b
	local mode = modes[api.nvim_get_mode().mode] or { api.nvim_get_mode().mode, "Blue" }
	local head = b.gitsigns_head
	local name = api.nvim_buf_get_name(0)
	name = name == "" and "[No Name]" or esc(fn.fnamemodify(name, ":t"))
	local flags = ""
	if vim.bo.modified then
		flags = flags .. " %#SlChange#" .. icon.modified
	end
	if vim.bo.readonly or not vim.bo.modifiable then
		flags = flags .. " %#SlLock#" .. icon.lock
	end

	local lsp = b.sl_lsp or ""
	local mix = b.sl_mix or ""
	local size = b.sl_size or ""
	local enc = vim.bo.fileencoding ~= "" and vim.bo.fileencoding or vim.o.encoding

	return table.concat({
		-- left
		"%#Moonfly",
		mode[2],
		"Mode# ",
		mode[1],
		" ",
		head and ("%#SlText# %#SlBlue# " .. icon.branch .. " " .. esc(head) .. " ") or "",
		git_diff(),
		"%#SlText# ",
		name,
		flags,
		"%<", -- truncate from here on narrow windows
		-- right
		"%#SlText#%=",
		diagnostics(),
		word_count(),
		lsp ~= "" and ("%#SlDim#" .. icon.lsp .. " " .. lsp .. "  ") or "",
		"%#SlText#%P  ",
		icon.line,
		" %l/%L  ",
		icon.col,
		" %c  ",
		icon.tab,
		" ",
		vim.bo.tabstop,
		" ",
		icon.space,
		" ",
		vim.bo.shiftwidth,
		"  ",
		icon.buf,
		" ",
		api.nvim_get_current_buf(),
		" ",
		icon.win,
		" ",
		api.nvim_get_current_win(),
		"  ",
		size ~= "" and (size .. "  ") or "",
		vim.bo.filetype ~= "" and vim.bo.filetype or "no ft",
		" ",
		"%#SlBlue# ",
		enc,
		" ",
		mix ~= "" and ("%#SlMix# " .. mix .. " ") or "",
	})
end

vim.o.statusline = "%!v:lua.Statusline()"
