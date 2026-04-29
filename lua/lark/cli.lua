-- lark.cli — thin wrapper around the `lark` CLI for headless calls.
--
-- All headless paths (Telescope source, action dispatch) come through here
-- so we have one place that owns:
--   * binary lookup (M.config.binary, defaults to "lark" on $PATH)
--   * stdout/stderr capture
--   * JSON parsing + error surfacing
--   * exit-code interpretation (1 = "not signed in" sentinel for the OAuth
--     subcommands; 0 = success; other = error)
--
-- Synchronous for now (vim.fn.system). vim.system (nvim 0.10+) gives us async
-- but the latency on `lark list --json` is ~50ms; not worth the complexity yet.

local M = {}

--- Run `lark <args...>` and return (stdout, stderr, exit_code).
--- @param args string[]  Subcommand + args, e.g. {"list", "--json"}
--- @return string stdout
--- @return string stderr
--- @return integer exit_code
function M.run(args)
  local config = require("lark").config
  local cmd = { config.binary }
  for _, a in ipairs(args) do
    table.insert(cmd, a)
  end

  -- Prefer vim.system on nvim 0.10+ (proper stderr separation, no shell).
  if vim.system then
    local result = vim.system(cmd, { text = true }):wait()
    return result.stdout or "", result.stderr or "", result.code or 0
  end

  -- Fallback: vim.fn.systemlist on older nvim. Loses stderr separation; we
  -- include it in stderr-via-redirect so callers can still surface it.
  local stdout = vim.fn.system(cmd)
  local exit_code = vim.v.shell_error
  return stdout, "", exit_code
end

--- Run a `lark` subcommand and decode JSON stdout. Returns (decoded, nil) on
--- success or (nil, err_message) when the call failed or stdout wasn't JSON.
--- @param args string[]
--- @return any|nil  Decoded JSON value
--- @return string|nil  Error message
function M.run_json(args)
  local stdout, stderr, code = M.run(args)
  if code ~= 0 then
    local trimmed = (stderr or ""):gsub("%s+$", "")
    return nil, string.format("`lark %s` exited with %d: %s",
      table.concat(args, " "), code,
      trimmed ~= "" and trimmed or "(no stderr)")
  end
  -- `luanil = { object = true, array = true }` makes JSON `null` decode to
  -- Lua `nil` instead of `vim.NIL` userdata. Without this, optional fields
  -- on `lark list --json` (quickkey, plugin_group, category, …) crash any
  -- `entry.quickkey ~= ""` style check downstream — userdata is truthy but
  -- can't be concatenated with `..`.
  local ok, decoded = pcall(vim.json.decode, stdout, {
    luanil = { object = true, array = true },
  })
  if not ok then
    return nil, string.format("`lark %s` produced non-JSON output: %s",
      table.concat(args, " "),
      stdout:sub(1, 200))
  end
  return decoded, nil
end

return M
