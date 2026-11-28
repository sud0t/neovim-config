-- The keys for Neovim's own multiple cursors inside the whole configuration (lua/plugins/multicursor.lua):
-- <M-j>/<M-k> add a cursor below/above, and <Esc> takes them away.
--   tests/run.sh multicursor
-- prints "ok: N checks", or what failed and exits with 1. A Neovim before 0.13 has no multiple cursors: there
-- the test only checks that the keys are left alone. To check the cursors, put a newer Neovim first in PATH:
--   PATH=/path/to/its/bin:$PATH tests/run.sh multicursor
-- Run it after changing that file and after a Neovim update: the cursors are new in Neovim, and what a mapping
-- may do to them has changed several times.
-- The keys are typed into a second Neovim (`nvim_input`): Neovim repeats a command at the other cursors when it
-- waits for a key, which it never does for keys that are fed in.

local harness = dofile(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)) .. "/harness.lua")
harness.whole_config()
local ok = harness.ok

local KEYS = { "<M-j>", "<M-k>", "<Esc>" }

local function without_cursors()
  for _, key in ipairs(KEYS) do
    ok(
      key .. " is unmapped in a Neovim without multiple cursors",
      vim.fn.maparg(key, "n") == "",
      vim.fn.maparg(key, "n")
    )
  end
end

local function with_cursors()
  local child = vim.fn.jobstart({ vim.v.progpath, "--embed", "--headless", "-i", "NONE" }, { rpc = true })
  local function lua(code, ...) return vim.rpcrequest(child, "nvim_exec_lua", code, { ... }) end

  --- Types `keys` into the second Neovim. (The requests that follow are answered once it waits for a key again.)
  local function press(keys)
    vim.rpcrequest(child, "nvim_input", keys)
    vim.wait(100)
  end

  --- A new buffer of `text` without cursors, the real one at `lnum` and byte column `col` (0-based).
  local function start(text, lnum, col)
    lua(
      [[
        local text, lnum, col = ...
        vim.api.nvim_buf_clear_namespace(0, vim.api.nvim_create_namespace "nvim.multicursor", 0, -1)
        vim.cmd "enew!"
        vim.api.nvim_buf_set_lines(0, 0, -1, false, text)
        vim.api.nvim_win_set_cursor(0, { lnum, col })
      ]],
      text,
      lnum,
      col
    )
  end

  --- Where the cursors are, as "line:column" (1-based line, 0-based byte column): the real one first, then
  --- the others from the top.
  local function cursors()
    return lua [[
      local at = vim.api.nvim_win_get_cursor(0)
      local found = { at[1] .. ":" .. at[2] }
      local others = vim.api.nvim_create_namespace "nvim.multicursor"
      for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(0, others, 0, -1, {})) do
        found[#found + 1] = (mark[2] + 1) .. ":" .. mark[3]
      end
      return table.concat(found, " ")
    ]]
  end

  local function lines() return table.concat(lua [[return vim.api.nvim_buf_get_lines(0, 0, -1, false)]], "|") end

  local function is(name, got, expected) ok(name, got == expected, got) end

  local run, err = xpcall(function()
    local text = { "one two three", "four five six", "ab", "", "seven eight nine", "ten eleven twelve" }
    local joined = table.concat(text, "|")

    start(text, 2, 5)
    press "<M-j>"
    is("<M-j> leaves a cursor and puts the real one on the line below", cursors(), "3:1 2:5")
    press "<M-j>"
    press "<M-j>"
    is("again adds below the lowest, in the column it began in", cursors(), "5:5 2:5 3:1 4:0")
    press "<M-k>"
    is("<M-k> adds above the highest", cursors(), "1:5 2:5 3:1 4:0 5:5")
    press "<M-k>"
    is("and nothing on the first line", cursors(), "1:5 2:5 3:1 4:0 5:5")

    press "ix"
    is(
      "what is typed appears at every cursor",
      lines(),
      "one txwo three|four xfive six|axb|x|sevenx eight nine|ten eleven twelve"
    )
    press "<Esc>"
    ok("<Esc> leaves Insert mode", lua [[return vim.fn.mode()]] == "n")
    is("and keeps the cursors", cursors(), "1:5 2:5 3:1 4:0 5:5")
    press "<Esc>"
    is("<Esc> in normal mode takes them away", cursors(), "1:5")
    press "u"
    is("an undo takes back what all of them typed", lines(), joined)

    start(text, 5, 6)
    press "2<M-k>"
    is("a count adds that many", cursors(), "3:1 4:0 5:6")
    press "0"
    is("a motion moves every cursor", cursors(), "3:0 4:0 5:0")
    press "<Esc>"
    press "$"
    is("and only the real one after <Esc>", cursors(), "3:1")

    start(text, 6, 0)
    press "<M-j>"
    is("<M-j> on the last line adds nothing", cursors(), "6:0")
    press "<Esc>"
    is("<Esc> without cursors changes nothing", cursors() .. " " .. lines(), "6:0 " .. joined)

    ok("nothing reported an error", lua [[return vim.v.errmsg]] == "", lua [[return vim.v.errmsg]])
  end, debug.traceback)

  pcall(vim.rpcrequest, child, "nvim_command", "qa!")
  return run, err
end

if vim.fn.exists "&follow" == 0 then
  harness.finish(xpcall(without_cursors, debug.traceback))
else
  harness.finish(with_cursors())
end
