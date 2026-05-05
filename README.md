# lark.nvim

Neovim integration for [larkline](https://github.com/TaylorFinklea/larkline) —
a Telescope-native picker over the full plugin catalog, plus a floating
terminal escape hatch.

## What it does

`:Telescope lark` opens a fuzzy-searchable picker over every larkline plugin.
`<CR>` invokes the plugin and pushes a results picker on top; `<CR>` on a
result row fires the primary action (open in browser / copy to clipboard /
open file in nvim / etc); `<C-a>` opens a sub-picker over all available
actions for that row. Chain actions (transition lists, detail drill-ins,
TOTP-copy) push fresh pickers on the stack — `<Esc>` returns to the
previous one. Forms (Bitwarden Generate Password, Atlassian New Issue) and
mini-apps (Docker Dashboard) fall back automatically to a floating terminal.

## Install

Using [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "TaylorFinklea/lark.nvim",
  dependencies = { "nvim-telescope/telescope.nvim" },  -- optional
  config = function()
    require("lark").setup({})
    -- Register the Telescope extension so `:Telescope lark` works.
    pcall(require("telescope").load_extension, "lark")
  end,
}
```

`telescope.nvim` is a *peer dependency*. Without it, lark.nvim still works
in floating-terminal mode (`:Lark`, `<C-l>`).

Requires `lark` v0.13.0+ on `$PATH` (the Telescope source uses
`lark list --json` and `lark action`, both new in v0.13.0).

## Default keymaps

| Keys | Mode | Action |
|---|---|---|
| `<C-l>` | n / t | Open the Telescope picker (auto-falls back to TUI if telescope isn't installed) |
| `<C-l><C-l>` | n / t | Open the floating-terminal TUI explicitly |

Override in your lazy.nvim spec via `keys = { … }` if needed.

## Previewers (v0.14.0+)

The results picker now renders the focused row's body in Telescope's
right-hand pane while you scroll. Reads an optional `preview` field on each
row (markdown by convention; plain text fine). Empty/missing → the pane
shows `(no preview available)`. The buffer's filetype is set to `markdown`,
so any markdown highlighter or treesitter `markdown` parser styles the
content for free.

| Plugin | Preview | Notes |
|---|---|---|
| GitHub (My PRs, Issues) | On by default | `search/issues` already returns the body. |
| Atlassian | Opt-in via `preview_full` setting | Default off. When on, list calls fetch issue descriptions / page bodies — adds latency. Confluence reducer is best-effort: prose pages render cleanly, macro-heavy pages may show residual placeholders. |
| Bitwarden (Vault) | On by default | Honors the existing `redact_secrets` setting — passwords / CVV / SSN are masked. |
| Other plugins | Empty (placeholder) | Plugin authors opt in by setting `preview` on each row. |

If your Telescope theme is `dropdown` or otherwise omits the previewer,
the picker keeps working — the previewer is silently ignored.

## Commands

| Command | Action |
|---|---|
| `:Telescope lark` | Telescope picker over the larkline plugin catalog |
| `:LarkTelescope` | Same picker without loading the Telescope extension first |
| `:Lark` | Open lark in a floating terminal |
| `:LarkToggle` | Toggle the floating terminal |
| `:LarkSearch [query]` | Open lark with a pre-filled search query |

## Context passed to lark

Whenever the floating terminal opens, these env vars are inherited by `lark`:

| Variable | Value |
|---|---|
| `LARK_CWD` | Git root of the current buffer, or `getcwd()` fallback |
| `LARK_FILE` | Absolute path of the current buffer |
| `LARK_FILETYPE` | Filetype of the current buffer |
| `NVIM` | msgpack-rpc socket path inherited from the parent (nvim ≥ 0.9) |

## Parent-editor integration (larkline v0.10+)

When lark runs inside `:terminal`, Neovim exposes its RPC socket as `$NVIM`.
lark plugins can use this to dispatch edits back to the parent editor.

```lua
-- Emit an action that opens a file in the parent nvim:
{ label = "Open in Neovim", kind = "nvim_edit", args = { "/path/to/file" } }

-- Choose a split mode (edit / split / vsplit / tabedit):
{ label = "Open (vsplit)", kind = "nvim_edit", args = { "/path/to/file", "vsplit" } }

-- Run an arbitrary ex command from Lua:
lark.nvim_exec(":LspInfo")   -- returns true/false
```

When `$NVIM` is not set (lark running outside nvim), `nvim_edit` falls back
to the system URL handler with a status flash that explains. `lark.nvim_exec`
is a no-op that returns `false`, so plugins can feature-detect:

```lua
if lark.env("NVIM") then
    -- surface nvim-specific actions
end
```

### Default overrides

Shipped plugins that emit `nvim_edit` today:

- `file-search` / `recent` — "Open in Neovim" and "Open (vsplit)"
- `notes` / `search` / `recent` — "Open in Neovim"

## Configuration

```lua
require("lark").setup({
  binary = "lark",        -- Override if lark isn't on $PATH
  width = 0.8,            -- Floating window width (fraction of editor)
  height = 0.8,           -- Floating window height (fraction)
  border = "rounded",     -- "rounded" | "single" | "double" | "none"
  detect_root = true,     -- Resolve LARK_CWD via `git rev-parse --show-toplevel`
})
```

## How the picker stacks work

`:Telescope lark` is the entry point. The picker stack grows as you drill in:

1. **Plugin picker** — every entry from `lark list --json`. `<CR>` invokes.
2. **Results picker** — items from the plugin's `on_run`. `<CR>` fires the
   primary action; `<C-a>` opens an action sub-picker.
3. **Chain pickers** — when a chain action returns a new view (e.g. picking
   a Jira issue → picking a transition target), a fresh picker stacks on top.
   `<Esc>` returns to the previous picker.
4. **Action sub-picker** — `<C-a>` from the results picker opens a Telescope
   list of every action available on the current row. `<CR>` on an action
   fires it.

## Future

- Lazy preview fetching (Approach B) — `preview_action` callback for
  plugins that don't want to pre-load every row's body.
- Treesitter highlighting beyond markdown filetype default.
- Attachments / images in previews.
- Streaming previews — live-update a row's preview while reading.
- Two-way streaming so `on_action` results update a Neovim buffer in real time.

## License

MIT — see [LICENSE](LICENSE). Same as larkline.
