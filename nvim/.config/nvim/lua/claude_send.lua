-- Send the visual selection to a Claude Code or Codex pane in tmux.
--
-- Pane choice: vim.g.agent_pane or vim.g.claude_pane (e.g. "%0") if set,
-- else a pane running Claude Code or Codex anywhere in tmux (nearest first,
-- see find_pane).
-- The text is pasted with bracketed paste, so newlines do not submit the
-- prompt: you land in the agent's pane and type your question.

local M = {}

-- Text placed before the selection. Fields: {path} {start} {end} {ft}
M.prefix = "From {path}:{start}-{end}:\n"

local function tmux(args, stdin)
	local res = vim.system(vim.list_extend({ "tmux" }, args), { stdin = stdin, text = true }):wait()
	if res.code ~= 0 then
		return nil, vim.trim(res.stderr or "")
	end
	return vim.trim(res.stdout or "")
end

-- Which agent a pane runs, from tmux's pane_current_command.
-- Claude Code's process title is "claude" or its version, e.g. "2.1.346";
-- Codex's is "codex".
local function agent_of(cmd)
	if cmd:match("claude") or cmd:match("^%d+%.%d+%.%d+$") then
		return "claude"
	end
	if cmd:match("codex") then
		return "codex"
	end
end

-- Searches every pane in tmux for Claude Code or Codex. One in Neovim's own
-- window wins, then one in the same session, then any other. At equal
-- distance the pane you sent to last wins, then Claude over Codex. If no pane
-- runs an agent, the only other pane in Neovim's window is used.
local function find_pane()
	local fixed = vim.g.agent_pane or vim.g.claude_pane
	if fixed then
		return fixed
	end
	local self = vim.env.TMUX_PANE
	local out, err = tmux({
		"list-panes",
		"-a",
		"-F",
		"#{pane_id}\t#{session_id}\t#{window_id}\t#{pane_current_command}",
	})
	if not out then
		return nil, err
	end
	local panes, me = {}, nil
	for line in out:gmatch("[^\n]+") do
		local id, sess, win, cmd = line:match("^(%S+)\t(%S+)\t(%S+)\t(.*)$")
		if id then
			local p = { id = id, sess = sess, win = win, cmd = cmd }
			if id == self then
				me = p
			else
				table.insert(panes, p)
			end
		end
	end
	if not me then
		return nil, "could not find Neovim's own pane " .. tostring(self)
	end

	local best, best_rank, same_win = nil, 0, {}
	for _, p in ipairs(panes) do
		if p.win == me.win then
			table.insert(same_win, p)
		end
		local agent = agent_of(p.cmd)
		if agent then
			local rank = (p.win == me.win and 30 or p.sess == me.sess and 20 or 10)
				+ (p.id == M.last and 2 or agent == "claude" and 1 or 0)
			if rank > best_rank then
				best, best_rank = p, rank
			end
		end
	end
	if best then
		return best.id
	end
	if #same_win == 1 then
		return same_win[1].id
	end
	return nil, "no Claude or Codex pane found (set vim.g.agent_pane, e.g. '%0')"
end

function M.send()
	if not vim.env.TMUX then
		vim.notify("claude_send: not inside tmux", vim.log.levels.ERROR)
		return
	end

	local mode = vim.fn.mode()
	local vstart, vend = vim.fn.getpos("v"), vim.fn.getpos(".")
	local lines = vim.fn.getregion(vstart, vend, { type = mode })
	vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)

	local l1, l2 = math.min(vstart[2], vend[2]), math.max(vstart[2], vend[2])
	local name = vim.api.nvim_buf_get_name(0)
	local fields = {
		path = name ~= "" and vim.fn.fnamemodify(name, ":~") or "[No Name]",
		start = l1,
		["end"] = l2,
		ft = vim.bo.filetype,
	}
	local prefix = M.prefix:gsub("{(%w+)}", function(k)
		return fields[k] ~= nil and tostring(fields[k]) or "{" .. k .. "}"
	end)
	local text = prefix .. table.concat(lines, "\n") .. "\n"

	local pane, err = find_pane()
	if not pane then
		vim.notify("claude_send: " .. err, vim.log.levels.ERROR)
		return
	end

	local ok, e = tmux({ "load-buffer", "-b", "nvim-claude", "-" }, text)
	if ok then
		ok, e = tmux({ "paste-buffer", "-p", "-d", "-b", "nvim-claude", "-t", pane })
	end
	if not ok then
		vim.notify("claude_send: " .. e, vim.log.levels.ERROR)
		return
	end
	M.last = pane
	-- Jump to the agent's pane, switching window and session if needed.
	if not tmux({ "switch-client", "-Z", "-t", pane }) then
		tmux({ "select-window", "-t", pane })
		tmux({ "select-pane", "-t", pane })
	end
end

return M
