-- Telescope extension entry point — registers `:Telescope lark`.
-- Convention: telescope.nvim auto-discovers `lua/telescope/_extensions/<name>.lua`
-- when `require("telescope").load_extension("<name>")` is called.

local has_telescope, telescope = pcall(require, "telescope")
if not has_telescope then
  error("lark.nvim Telescope integration requires nvim-telescope/telescope.nvim")
end

return telescope.register_extension({
  exports = {
    -- `:Telescope lark` opens the plugin catalog picker.
    lark = function(opts)
      require("lark.picker").plugins(opts)
    end,
    -- Explicit alias so `:Telescope lark plugins` also works.
    plugins = function(opts)
      require("lark.picker").plugins(opts)
    end,
  },
})
