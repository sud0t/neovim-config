-- The only place that touches leetcode.nvim's internals for the sign-in from the browser
-- (lua/user/leetcode/init.lua): a button on its sign-in page, a :Leet subcommand, its cookie file, its check of
-- a session with LeetCode, its menu and its signed-in state. None of these is the plugin's API: after an
-- update of the plugin, run tests/run.sh leetcode. Its modules are required only inside functions: they capture
-- the configuration when first required and fail before :Leet has started.
local M = {}

-- leetcode.nvim caches the cookie file by its modification time in whole seconds (lua/leetcode/cache/cookie.lua,
-- Cookie.get): a second store within the same second would leave the plugin sending the first cookie. Stores at
-- least this far apart fall in different seconds. Within one sign-in attempt that holds; a paste, or a cancel
-- and a quick new attempt, can still store within the same second (rare).
M.MIN_STORE_INTERVAL_MS = 1000

-- The label of leetcode.nvim's own button for a pasted cookie, which messages point to.
M.COOKIE_BUTTON = "Sign in (By Cookie)"

local PRIVATE = 384 -- 0600

local button -- the one add_button made: the sign-in page lives as long as Neovim, and add_button runs per :Leet

local function changed_text(what)
  return ("leetcode.nvim changed: %s (lua/user/leetcode/plugin.lua; run tests/run.sh leetcode)"):format(what)
end
local function changed(what) error(changed_text(what), 0) end

local function signin_buttons()
  local page = require "leetcode-ui.group.page.signin"
  local Object = require "nui.object"
  local Buttons = require "leetcode-ui.group.buttons.menu"
  for _, item in ipairs(type(page._) == "table" and page._.items or {}) do
    -- (is_instance raises on a table that is no object)
    if type(item) == "table" and item.class and Object.is_instance(item, Buttons) then return item end
  end
  changed "its sign-in page has no button list"
end

--- Puts a button first on the sign-in page (the cursor's first stop, and what <CR> presses there) and redraws
--- the menu. Once per Neovim: later calls do nothing. Raises when another button there has `spec.key`.
---@param spec { text: string, icon: string, key: string, on_press: fun() }
function M.add_button(spec)
  local list = signin_buttons()
  if button and vim.tbl_contains(list._.items, button) then return end
  for _, item in ipairs(list._.items) do
    if type(item._) == "table" and item._.opts and item._.opts.sc == spec.key then
      error(("leetcode.nvim's sign-in page has a button on %s already"):format(spec.key), 0)
    end
  end
  local Button = require "leetcode-ui.lines.button.menu"
  button = Button(spec.text, { icon = spec.icon, sc = spec.key, on_press = spec.on_press })
  table.insert(list._.items, 1, button)
  _G._Lc_state.menu:draw()
end

--- Adds `:Leet cookie <name>`, which calls `fn` (with the plugin's table of options, which it may ignore).
---@param name string
---@param fn fun()
function M.add_cookie_command(name, fn)
  local commands = require("leetcode.command").commands
  if type(commands) ~= "table" or type(commands.cookie) ~= "table" then changed "it has no :Leet cookie commands" end
  local taken = commands.cookie[name]
  if taken and taken[1] ~= fn then error((":Leet cookie %s is leetcode.nvim's own now"):format(name), 0) end
  commands.cookie[name] = { fn }
end

--- "com" or "cn", as leetcode.nvim is set up.
---@return string
function M.domain() return require("leetcode.config").domain end

--- Whether leetcode.nvim holds a session LeetCode accepted.
---@return boolean
function M.signed_in() return require("leetcode.config").auth.is_signed_in == true end

--- The name of the LeetCode account leetcode.nvim is signed in to.
---@return string
function M.user_name()
  local name = require("leetcode.config").auth.name
  if type(name) ~= "string" or name == "" then changed "it keeps no account name after a sign-in (config.auth.name)" end
  return name
end

--- The file leetcode.nvim keeps its cookie in. The plugin computes it in lua/leetcode/cache/cookie.lua when that
--- module is first required; `store` checks at every sign-in that both agree.
---@return string
function M.cookie_path()
  local config = require "leetcode.config"
  if not config.storage.cache then error("leetcode.nvim has not started: its cache directory is not set", 0) end
  return config.storage.cache:joinpath(("cookie%s"):format(config.is_cn and "_cn" or "")).filename
end

-- What leetcode.nvim reads from its cookie file, or nil when it reads nothing there.
local function stored()
  local read, text = pcall(require("leetcode.cache.cookie").read)
  return read and text or nil
end

--- Stores the Cookie string `cookie` where leetcode.nvim reads it, in a file only the user can read, without
--- checking it with LeetCode. Returns why it could not (a text that never holds the cookie).
---@param cookie string
---@return string? problem
function M.store(cookie)
  local _, bad = require("leetcode.cache.cookie").parse(cookie)
  if bad then return "the session is not in the form leetcode.nvim takes" end
  local path = M.cookie_path()
  local fd, open_err = vim.uv.fs_open(path, "w", PRIVATE)
  if not fd then return open_err end
  -- (before the write: a file the paste prompt made is 0644, and its mode stays as it was)
  local chmoded, chmod_err = vim.uv.fs_fchmod(fd, PRIVATE)
  local written, write_err
  if chmoded then
    written, write_err = vim.uv.fs_write(fd, cookie)
  end
  vim.uv.fs_close(fd)
  if not chmoded then return ("%s: %s"):format(path, chmod_err) end
  if not written then return ("%s: %s"):format(path, write_err) end
  if stored() ~= cookie then return changed_text(("it does not read its cookie from %s"):format(path)) end
end

--- Whether leetcode.nvim's cookie file still holds `cookie`.
---@param cookie string
---@return boolean
function M.holds(cookie) return stored() == cookie end

--- Narrows the cookie file a paste may have made (0644) to the user.
function M.protect_cookie_file()
  local path = M.cookie_path()
  if vim.uv.fs_stat(path) then assert(vim.uv.fs_chmod(path, PRIVATE)) end
end

--- Checks the stored cookie with LeetCode without blocking Neovim. `on_done` is called once, on the main loop:
--- "ok"; "refused" and the plugin's reason (the plugin has then deleted the cookie file and forgotten the
--- session); "failed", maybe a reason and maybe the HTTP status (the file is kept); or "timeout" when no answer
--- came within `timeout_ms`. A reason is a fixed text: never LeetCode's words, nor an error raised while the
--- cookie was in play.
---@param timeout_ms integer
---@param on_done fun(answer: "ok"|"refused"|"failed"|"timeout", reason: string?, status: integer?)
function M.verify(timeout_ms, on_done)
  local answered = false
  local timer = assert(vim.uv.new_timer())
  local function answer(...)
    if answered then return end
    answered = true
    if not timer:is_closing() then
      timer:stop()
      timer:close()
    end
    on_done(...)
  end
  -- (plenary.curl never calls back when curl itself fails, and leetcode.nvim retries server errors)
  timer:start(timeout_ms, 0, vim.schedule_wrap(function() answer "timeout" end))
  local started = pcall(require("leetcode.api.auth").user, function(_, err)
    if not err then
      answer "ok"
    elseif err.code == nil then
      -- Only Auth.handle (lua/leetcode/api/auth.lua) makes an error without a code, and its messages are
      -- string literals there ("Cookie expired?", ...): they hold nothing LeetCode sent.
      answer("refused", tostring(err.msg))
    else
      -- (not err.msg: lua/leetcode/api/utils.lua, handle_res, builds it from the body of LeetCode's answer)
      answer("failed", nil, err.status)
    end
  end)
  -- (plenary's error on a failed start quotes curl's arguments, the Cookie header among them)
  if not started then answer("failed", "leetcode.nvim could not start its request") end
end

--- Opens leetcode.nvim's signed-in menu.
function M.start_session() require("leetcode.command").start_user_session() end

--- Shows the sign-in page, unless the menu shows it already.
function M.show_signin()
  local menu = _G._Lc_state and _G._Lc_state.menu
  if menu and menu._.items[1] ~= require "leetcode-ui.group.page.signin" then
    require("leetcode.command").set_menu_page "signin"
  end
end

return M
