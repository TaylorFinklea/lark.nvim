-- lark.actions — dispatch a single ItemAction via `lark action` and translate
-- the JSON outcome into Telescope-side side effects.
--
-- The contract:
--   lark action <plugin> --action-json '<JSON>' [--confirm]
--   → stdout JSON of one of:
--       {"outcome":"side", "summary":"...", "stdout":"..."?}
--       {"outcome":"chained", "output": <PluginOutput>}
--       {"outcome":"needs_confirmation", "command":"...", "args":[...], "description":"..."}

local M = {}

local cli = require("lark.cli")

--- Surface a multi-line shell stdout — short ones via vim.notify, long ones
--- in a scratch floating buffer so the user can scroll/search/copy.
local function show_stdout(title, body)
  if body == nil or body == "" then
    return
  end
  local lines = vim.split(body, "\n", { plain = true })
  if #lines <= 8 and #body < 480 then
    vim.notify(title .. "\n" .. body, vim.log.levels.INFO)
    return
  end
  -- Long output → scratch float.
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].filetype = "text"
  local width = math.floor(vim.o.columns * 0.7)
  local height = math.min(#lines + 2, math.floor(vim.o.lines * 0.7))
  vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2),
    col = math.floor((vim.o.columns - width) / 2),
    border = "rounded",
    title = " " .. title .. " ",
    title_pos = "center",
    style = "minimal",
  })
end

--- Dispatch one action. Optional `on_chain` callback receives the chained
--- PluginOutput so the caller (results picker) can push a new picker on top.
--- Returns nothing — outcomes are surfaced via vim.notify or the on_chain
--- callback.
--- @param plugin_name string  Name of the plugin owning the action
--- @param action table         The ItemAction (decoded JSON, will be re-encoded)
--- @param on_chain function    (output: table) → void
function M.dispatch(plugin_name, action, on_chain)
  local action_json = vim.json.encode(action)
  local outcome, err = cli.run_json({
    "action",
    plugin_name,
    "--action-json",
    action_json,
  })
  if err then
    vim.notify("lark.nvim: action failed — " .. err, vim.log.levels.ERROR)
    return
  end

  local kind = outcome.outcome
  if kind == "side" then
    local summary = outcome.summary or "(action completed)"
    if outcome.stdout and outcome.stdout ~= "" then
      show_stdout(summary, outcome.stdout)
    else
      vim.notify(summary, vim.log.levels.INFO)
    end
  elseif kind == "chained" then
    if on_chain and outcome.output then
      on_chain(outcome.output)
    else
      vim.notify("lark.nvim: chain produced output but no handler is attached",
        vim.log.levels.WARN)
    end
  elseif kind == "needs_confirmation" then
    M._handle_confirmation(plugin_name, action, outcome, on_chain)
  else
    vim.notify("lark.nvim: unknown action outcome `" .. tostring(kind) .. "`",
      vim.log.levels.ERROR)
  end
end

--- Internal: prompt the user to confirm a shell action then re-dispatch with
--- --confirm. Uses vim.fn.confirm for synchronous Y/N (no async needed; the
--- prompt blocks the editor briefly which matches the TUI's behaviour).
function M._handle_confirmation(plugin_name, action, outcome, on_chain)
  local cmd_preview = (outcome.command or "?")
    .. " "
    .. table.concat(outcome.args or {}, " ")
  local prompt = string.format(
    "Run shell command?\n\n  %s\n\n%s",
    cmd_preview,
    outcome.description or ""
  )
  local choice = vim.fn.confirm(prompt, "&Yes\n&No", 2, "Question")
  if choice ~= 1 then
    vim.notify("lark.nvim: cancelled", vim.log.levels.INFO)
    return
  end
  -- Re-issue with --confirm. Reuse run_json since the second call always
  -- produces a non-confirmation outcome.
  local action_json = vim.json.encode(action)
  local result, err = cli.run_json({
    "action",
    plugin_name,
    "--action-json",
    action_json,
    "--confirm",
  })
  if err then
    vim.notify("lark.nvim: action failed — " .. err, vim.log.levels.ERROR)
    return
  end
  -- The post-confirm outcome should be `side` (with stdout) or `chained`.
  -- Recurse one level by re-using the same dispatcher logic.
  if result.outcome == "side" then
    local summary = result.summary or "(done)"
    if result.stdout and result.stdout ~= "" then
      show_stdout(summary, result.stdout)
    else
      vim.notify(summary, vim.log.levels.INFO)
    end
  elseif result.outcome == "chained" and on_chain and result.output then
    on_chain(result.output)
  end
end

--- Open a sub-Telescope picker over `actions` so the user can pick which
--- one to fire (bound to <C-k> in the results picker).
function M.action_picker(plugin_name, item, on_chain)
  local pickers = require("telescope.pickers")
  local finders = require("telescope.finders")
  local conf = require("telescope.config")
  local tactions = require("telescope.actions")
  local action_state = require("telescope.actions.state")

  if not item.actions or #item.actions == 0 then
    vim.notify("lark.nvim: this row has no actions", vim.log.levels.WARN)
    return
  end

  pickers.new({}, {
    prompt_title = (item.label or "Item") .. " — actions",
    finder = finders.new_table({
      results = item.actions,
      entry_maker = function(act)
        return {
          value = act,
          display = (act.label or act.kind or "?") .. "  [" .. (act.kind or "?") .. "]",
          ordinal = (act.label or "") .. " " .. (act.kind or ""),
        }
      end,
    }),
    sorter = conf.values.generic_sorter({}),
    attach_mappings = function(prompt_bufnr, _map)
      tactions.select_default:replace(function()
        local sel = action_state.get_selected_entry()
        tactions.close(prompt_bufnr)
        if sel then
          M.dispatch(plugin_name, sel.value, on_chain)
        end
      end)
      return true
    end,
  }):find()
end

return M
