-- lark.previewer — Telescope buffer previewer for `lark` results pickers.
--
-- Reads `entry.value.preview` (a string supplied by the plugin in the
-- PluginOutput JSON wire format) and writes it into the preview buffer.
-- Synchronous fill: the data is already on the entry, no async work needed.
--
-- The buffer's filetype is set to `markdown` so users with treesitter or
-- markdown highlighting plugins get rich rendering for free. Plugins are
-- expected to populate `preview` with markdown by convention but plain
-- text is fine.
--
-- Empty/nil preview → placeholder text. The pane never crashes.

local M = {}

local PLACEHOLDER = "(no preview available)"

--- Build a Telescope buffer previewer that renders `entry.value.preview`.
--- @return table  A previewer instance suitable for `pickers.new({ previewer = ... })`.
function M.build()
  local previewers = require("telescope.previewers")
  return previewers.new_buffer_previewer({
    title = "Preview",
    define_preview = function(self, entry, _status)
      local bufnr = self.state.bufnr
      if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
        return
      end

      local preview = entry and entry.value and entry.value.preview
      local lines
      if type(preview) == "string" and preview ~= "" then
        -- Split on \n; nvim_buf_set_lines wants a list with no embedded newlines.
        lines = vim.split(preview, "\n", { plain = true })
      else
        lines = { PLACEHOLDER }
      end

      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
      -- Markdown by convention; harmless plain-text fallback.
      vim.bo[bufnr].filetype = "markdown"
    end,
  })
end

return M
