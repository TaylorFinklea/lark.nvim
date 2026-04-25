-- lark.picker — Telescope picker over the larkline plugin catalog.
--
-- Renders one entry per discovered command (multi-command plugins are flattened
-- by larkline's `lark list --json` output, so each entry is independently
-- runnable). Hitting <CR> on an entry triggers Phase F: invoke the plugin
-- and push a results picker. Until Phase F lands, <CR> falls back to opening
-- the floating-terminal TUI scoped to that plugin via `lark --query`.

local M = {}

local function safe_require(name)
  local ok, mod = pcall(require, name)
  if not ok then
    return nil
  end
  return mod
end

--- Format a `ListEntry` (from `lark list --json`) as a Telescope display row.
--- Format: "<icon> <name>  <plugin_group?>  <quickkey?>"
local function format_entry(entry)
  local pieces = {}
  table.insert(pieces, entry.icon or "•")
  table.insert(pieces, entry.name or "?")
  if entry.plugin_group and entry.plugin_group ~= "" then
    table.insert(pieces, "[" .. entry.plugin_group .. "]")
  end
  if entry.quickkey and entry.quickkey ~= "" then
    table.insert(pieces, "(" .. entry.quickkey .. ")")
  end
  return table.concat(pieces, "  ")
end

--- Search-matchable string: name + group + description + quickkey + category.
local function search_text(entry)
  return table.concat({
    entry.name or "",
    entry.plugin_group or "",
    entry.description or "",
    entry.quickkey or "",
    entry.category or "",
  }, " ")
end

--- Build the Telescope picker over the plugin catalog. Called by the
--- registered Telescope extension (`:Telescope lark`) and by `M.open()`.
--- @param opts table|nil  Telescope picker options (theme, layout, etc.)
function M.plugins(opts)
  opts = opts or {}

  local pickers = safe_require("telescope.pickers")
  local finders = safe_require("telescope.finders")
  local conf = safe_require("telescope.config")
  local actions = safe_require("telescope.actions")
  local action_state = safe_require("telescope.actions.state")
  if not (pickers and finders and conf and actions and action_state) then
    vim.notify(
      "lark.nvim: telescope.nvim is not installed. Install it as a peer dep, "
        .. "or use :Lark for the floating terminal.",
      vim.log.levels.ERROR
    )
    return
  end

  local cli = require("lark.cli")
  local entries, err = cli.run_json({ "list", "--json" })
  if err then
    vim.notify("lark.nvim: " .. err, vim.log.levels.ERROR)
    return
  end
  if not entries or #entries == 0 then
    vim.notify("lark.nvim: no plugins found. Try `lark plugin sync`.", vim.log.levels.WARN)
    return
  end

  pickers.new(opts, {
    prompt_title = "Larkline Plugins",
    finder = finders.new_table({
      results = entries,
      entry_maker = function(item)
        return {
          value = item,
          display = format_entry(item),
          ordinal = search_text(item),
        }
      end,
    }),
    sorter = conf.values.generic_sorter(opts),
    attach_mappings = function(prompt_bufnr, _map)
      actions.select_default:replace(function()
        local selection = action_state.get_selected_entry()
        actions.close(prompt_bufnr)
        if not selection then
          return
        end
        -- Phase E placeholder: until Phase F's results picker lands, drop into
        -- the floating-terminal TUI pre-filtered for the picked plugin. Lets
        -- users get value from `:Telescope lark` immediately.
        local lark = require("lark")
        lark.search(selection.value.name)
      end)
      return true
    end,
  }):find()
end

--- Convenience entry point matching the lark.nvim init module shape.
function M.open()
  M.plugins({})
end

return M
