-- lark.results — Telescope picker over a PluginOutput's `items`.
--
-- Called by lark.picker when the user picks a plugin from the catalog. Runs
-- `lark invoke <plugin>`, gets back a PluginOutput JSON, and:
--   * Falls back to floating terminal if the output has a form or layout
--     (mini app) — those don't translate to Telescope.
--   * Otherwise, builds a finder from output.items, with each entry's
--     `actions` table preserved on the entry.
--
-- Mappings on the results picker:
--   <CR>   → fire the first action in the row's `actions` list
--   <C-a>  → open a sub-picker showing all actions for the row
--   <Esc>  → close (Telescope default; chain pickers stack naturally)

local M = {}

local cli = require("lark.cli")
local actions_mod = require("lark.actions")

local function format_row(item)
  local pieces = { item.icon or "•" }
  table.insert(pieces, item.label or "?")
  if item.detail and item.detail ~= "" then
    table.insert(pieces, "— " .. item.detail)
  end
  return table.concat(pieces, "  ")
end

local function search_text(item)
  return table.concat({
    item.label or "",
    item.detail or "",
    item.copy_text or "",
  }, " ")
end

--- Build a Telescope picker over the items in a `PluginOutput`. The returned
--- function is called recursively for chained outputs (push-on-stack
--- semantics — Telescope's nested-picker behaviour gives us <Esc> = back
--- for free).
--- @param plugin_name string  Plugin owning these items (for action dispatch)
--- @param output table        Decoded PluginOutput JSON
function M.show(plugin_name, output)
  -- Forms and mini-apps don't fit Telescope's picker model. Drop into the
  -- floating terminal so the user gets the full TUI for those flows.
  if output.form or output.layout then
    local why = output.form and "form input" or "mini-app layout"
    vim.notify(
      "lark.nvim: `" .. plugin_name .. "` requires " .. why
        .. " — opening floating terminal instead",
      vim.log.levels.INFO
    )
    require("lark").search(plugin_name)
    return
  end

  local items = output.items or {}
  if #items == 0 then
    vim.notify(
      "lark.nvim: `" .. plugin_name .. "` returned no items"
        .. (output.title and (" (" .. output.title .. ")") or ""),
      vim.log.levels.INFO
    )
    return
  end

  local pickers = require("telescope.pickers")
  local finders = require("telescope.finders")
  local conf = require("telescope.config")
  local tactions = require("telescope.actions")
  local action_state = require("telescope.actions.state")

  -- Push-on-stack: pass `M.show` as the on_chain callback so chained outputs
  -- open a fresh picker on top of the current one. Esc pops back.
  local function on_chain(next_output)
    M.show(plugin_name, next_output)
  end

  pickers.new({}, {
    prompt_title = output.title or plugin_name,
    finder = finders.new_table({
      results = items,
      entry_maker = function(item)
        return {
          value = item,
          display = format_row(item),
          ordinal = search_text(item),
        }
      end,
    }),
    sorter = conf.values.generic_sorter({}),
    attach_mappings = function(prompt_bufnr, map)
      tactions.select_default:replace(function()
        local sel = action_state.get_selected_entry()
        tactions.close(prompt_bufnr)
        if not sel then
          return
        end
        local item = sel.value
        if not item.actions or #item.actions == 0 then
          -- Fallback: copy the row's copy_text or label so the user gets
          -- *something* useful even on a passive item (typical for "No
          -- results found" placeholders or pure-display rows).
          local copyable = item.copy_text or item.label
          if copyable and copyable ~= "" then
            vim.fn.setreg("+", copyable)
            vim.notify("Copied to clipboard: " .. copyable, vim.log.levels.INFO)
          else
            vim.notify("No actions on this row", vim.log.levels.WARN)
          end
          return
        end
        actions_mod.dispatch(plugin_name, item.actions[1], on_chain)
      end)
      -- <C-a> opens the action sub-picker. Insert + Normal both bound so
      -- the muscle memory works whichever mode you're in.
      map("i", "<C-a>", function()
        local sel = action_state.get_selected_entry()
        tactions.close(prompt_bufnr)
        if sel then
          actions_mod.action_picker(plugin_name, sel.value, on_chain)
        end
      end)
      map("n", "<C-a>", function()
        local sel = action_state.get_selected_entry()
        tactions.close(prompt_bufnr)
        if sel then
          actions_mod.action_picker(plugin_name, sel.value, on_chain)
        end
      end)
      return true
    end,
  }):find()
end

--- Convenience: invoke a plugin by name, then show its results.
--- Used by lark.picker on <CR>.
function M.invoke_and_show(plugin_name)
  local output, err = cli.run_json({ "invoke", plugin_name })
  if err then
    vim.notify("lark.nvim: invoke failed — " .. err, vim.log.levels.ERROR)
    return
  end
  M.show(plugin_name, output)
end

return M
