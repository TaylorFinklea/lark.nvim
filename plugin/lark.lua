-- Auto-setup: if the user loads via lazy.nvim with config = true,
-- setup() is called automatically. This file provides a fallback
-- for users who add the plugin path manually without calling setup().

if vim.g.loaded_lark then
  return
end
vim.g.loaded_lark = true

-- Default keymap (v3): Ctrl+L opens the Telescope picker, Ctrl+L Ctrl+L
-- opens the floating-terminal TUI as escape hatch. Falls back to TUI
-- automatically if telescope.nvim isn't installed.
--
-- Users can override these in their lazy.nvim spec via the `keys` field.

local function open_telescope_or_tui()
  local has_telescope = pcall(require, "telescope")
  if has_telescope then
    require("lark").telescope()
  else
    require("lark").toggle()
  end
end

local function open_tui()
  require("lark").toggle()
end

vim.keymap.set("n", "<C-l>", open_telescope_or_tui,
  { desc = "Lark: Telescope picker (or TUI if no Telescope)", silent = true })
vim.keymap.set("t", "<C-l>", open_telescope_or_tui,
  { desc = "Lark: Telescope picker (or TUI if no Telescope)", silent = true })

-- Double-tap drops into the legacy floating-terminal TUI explicitly.
vim.keymap.set("n", "<C-l><C-l>", open_tui,
  { desc = "Lark: floating-terminal TUI", silent = true })
vim.keymap.set("t", "<C-l><C-l>", open_tui,
  { desc = "Lark: floating-terminal TUI", silent = true })
