-- lark.fallback — escape hatch for plugins that can't render in Telescope.
--
-- Forms (Bitwarden Generate Password, Atlassian New Issue, …) and mini-apps
-- (Docker Dashboard, AI Projects) are inherently full-screen TUI experiences.
-- When `lark invoke <plugin>` returns a PluginOutput with `form` or `layout`
-- set, we open a floating terminal with `lark <plugin>` so the user can
-- complete the flow there — same as the v2 `:Lark` experience, scoped to
-- the picked plugin.
--
-- Centralised here so the rationale + UX (the explanatory vim.notify) lives
-- in one place rather than scattered through results.lua.

local M = {}

local KIND_FORM = "form"
local KIND_MINI_APP = "mini-app"

--- Show a notify line so the user understands the picker isn't just closing
--- on them, then drop into the floating terminal pre-filtered for `plugin`.
--- @param plugin_name string  Plugin to launch
--- @param reason string|nil   "form" / "mini-app" / nil
function M.run_in_terminal(plugin_name, reason)
  local explanation
  if reason == KIND_FORM then
    explanation = "requires form input"
  elseif reason == KIND_MINI_APP then
    explanation = "is a mini-app (split-pane TUI)"
  else
    explanation = "needs the full TUI"
  end
  vim.notify(
    string.format(
      "lark.nvim: `%s` %s — opening floating terminal",
      plugin_name,
      explanation
    ),
    vim.log.levels.INFO
  )
  require("lark").search(plugin_name)
end

--- Predicate: should this PluginOutput fall back to the TUI?
--- Returns (true, reason) or (false, nil).
--- @param output table|nil  Decoded PluginOutput JSON
--- @return boolean needs_fallback
--- @return string|nil reason
function M.needs_fallback(output)
  if output == nil then
    return false, nil
  end
  if output.form ~= nil then
    return true, KIND_FORM
  end
  if output.layout ~= nil then
    return true, KIND_MINI_APP
  end
  return false, nil
end

return M
