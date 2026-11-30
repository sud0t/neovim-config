-- The only place that touches leetcode.nvim's internals: for the sign-in from the browser
-- (lua/user/leetcode/init.lua) a button on its sign-in page, a :Leet subcommand, its cookie file, its check of a
-- session with LeetCode, its menu and its signed-in state; how it starts (always in a tab of its own) and the
-- guards on its requests; and where its buffers, tabs and problems are and how it names solution files. Each
-- replaced function is checked as it is installed, and has a test that fails when the plugin stops calling it.
-- None of these is the plugin's API: after an update of the plugin, run
-- tests/run.sh leetcode leetcode_problem leetcode_exit leetcode_python. Its modules are required only inside
-- functions: they capture the configuration when first required and fail before :Leet has started.
local errors = require "user.leetcode.errors"

local M = {}

--- How long, in seconds, curl may take over a run, a submission or a check of their verdict before it gives up
--- (exit 28), instead of leaving the runner busy for as long as a connection hangs.
M.REQUEST_MAX_S = 30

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
  return ("leetcode.nvim changed: %s (lua/user/leetcode/plugin.lua; run tests/run.sh leetcode leetcode_problem leetcode_exit leetcode_python)"):format(
    what
  )
end
local function changed(what) error(changed_text(what), 0) end

--- Whether leetcode.nvim has been loaded (by the first :Leet). Asking loads nothing: requiring one of its modules
--- would make lazy.nvim load it.
---@return boolean
function M.loaded() return package.loaded["leetcode.config"] ~= nil end

-- leetcode.nvim's global state: its menu and its open problems.
local function state()
  local lc_state = _G._Lc_state
  if type(lc_state) ~= "table" or type(lc_state.questions) ~= "table" then
    changed "it keeps no state in _G._Lc_state (menu, questions)"
  end
  return lc_state
end

-- The open problems and their tab pages, in the order leetcode.nvim opened them.
local function question_tabs()
  local utils = require "leetcode.utils"
  if type(utils.question_tabs) ~= "function" then changed "it has no list of problem tabs (utils.question_tabs)" end
  return utils.question_tabs()
end

--- The filetype of leetcode.nvim's own buffers (menu, description, console, info and its other popups). Only
--- once loaded.
---@return string
function M.filetype()
  local name = require("leetcode.config").name
  if type(name) ~= "string" then changed "its buffers have no filetype of their own (config.name)" end
  return name
end

--- The menu's buffer, while it exists.
---@return integer?
function M.menu_buffer()
  if not M.loaded() then return nil end
  local menu = state().menu
  local buf = menu and menu.bufnr
  if buf and vim.api.nvim_buf_is_valid(buf) then return buf end
end

--- What `tabpage` (0: the current one) is to leetcode.nvim: "menu", "problem", or nil for a tab of its own.
---@param tabpage integer
---@return "menu"|"problem"|nil
function M.tab_kind(tabpage)
  if not M.loaded() then return nil end
  if tabpage == 0 then tabpage = vim.api.nvim_get_current_tabpage() end
  local menu = state().menu
  local win = menu and menu.winid
  if win and vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_tabpage(win) == tabpage then return "menu" end
  for _, tab in ipairs(question_tabs()) do
    if tab.tabpage == tabpage then return "problem" end
  end
end

--- The problem and language of the solution file leetcode.nvim names `name`, or nil for another name. The
--- inverse of lua/leetcode-ui/question.lua, Question:path: "<frontend id>.<slug>[.<alt>].<ext>", where the
--- extension and the alt name the language. Requires leetcode.nvim's language list: lazy.nvim loads the plugin,
--- without starting it, if :Leet has not.
--- A legacy name, "<id>.<slug>-<language>.<ext>", which leetcode.nvim still reads when such a file exists, has no
--- true inverse: it reads as the form above, with "-<language>" in the slug, and the language is the one without
--- an alt for that extension. Both can be wrong: "1.two-sum-python.py" (Python 2) gives the slug "two-sum-python"
--- and python3. For such a name the slug and `lang` are guesses, and a caller that acts on `lang` must treat them
--- as such.
---@param name string a file name, without its directory
---@return { id: string, slug: string, lang: string }?
function M.parse_solution_name(name)
  local id, middle, ext = name:match "^([^.]+)%.(.-)%.([^.]+)$"
  if not id then return nil end
  local slug, alt = middle:match "^(.*)%.([^.]+)$"
  slug = slug or middle
  local langs = require("leetcode.config").langs
  if type(langs) ~= "table" then changed "it has no language list (config.langs)" end
  local found
  for _, lang in ipairs(langs) do
    if lang.ft == ext and lang.alt == alt then
      if found then
        changed(("two of its languages name their files *.%s%s"):format(alt and (alt .. ".") or "", ext))
      end
      found = lang
    end
  end
  if not found or slug == "" then return nil end
  return { id = id, slug = slug, lang = found.slug }
end

---@class user.leetcode.OpenProblem
---@field slug string the problem's title slug
---@field lang string the language of its solution, as leetcode.nvim names languages ("python3")
---@field link string its page on the website
---@field tabpage integer
---@field winid integer the solution's window
---@field bufnr integer the solution's buffer

--- The problems open in leetcode.nvim, in the order of their tabs (none before the first :Leet).
---@return user.leetcode.OpenProblem[]
function M.open_problems()
  if not M.loaded() then return {} end
  local problems = {}
  for _, tab in ipairs(question_tabs()) do
    local q = tab.question
    local problem = {
      slug = type(q.q) == "table" and q.q.title_slug or nil,
      lang = q.lang,
      link = type(q.cache) == "table" and q.cache.link or nil,
      tabpage = tab.tabpage,
      winid = q.winid,
      bufnr = q.bufnr,
    }
    for _, field in ipairs { "slug", "lang", "link" } do
      if type(problem[field]) ~= "string" then
        changed "its problems lack a slug, language or link (question.q.title_slug, question.lang, question.cache.link)"
      end
    end
    problems[#problems + 1] = problem
  end
  table.sort(
    problems,
    function(a, b) return vim.api.nvim_tabpage_get_number(a.tabpage) < vim.api.nvim_tabpage_get_number(b.tabpage) end
  )
  return problems
end

--- Whether `buf` is the solution buffer of a problem open in leetcode.nvim, which the plugin deletes, edits and all,
--- when the problem's window closes (lua/leetcode-ui/question.lua, _unmount). The buffer of a language left by
--- :Leet lang is not: it stays loaded. Unlike open_problems, it holds until the plugin has forgotten the problem,
--- after its window has closed.
---@param buf integer
---@return boolean
function M.is_problem_buffer(buf)
  if not M.loaded() then return false end
  return vim.iter(state().questions):any(function(q) return q.bufnr == buf end)
end

local start_tab -- the tab page the last :Leet was run from
local standalone_off = false

--- Makes every :Leet start leetcode.nvim in a tab of its own, whatever else is open. Without this the plugin
--- replaces the window's buffer when no other buffer is listed (the dashboard, an empty Neovim), `:Leet exit` then
--- runs `qa!`, and a single modified buffer is deleted with its edits (lua/leetcode.lua, should_skip). Notes the
--- tab :Leet was run from (`start_tab`). Once per Neovim, from lua/plugins/leetcode.lua: later calls do nothing.
function M.never_standalone()
  if standalone_off then return end
  local leetcode = require "leetcode"
  if type(leetcode.should_skip) ~= "function" then
    changed "it no longer decides how to start in leetcode.should_skip"
  end
  -- (the plugin calls it through its module table: lua/leetcode-plugins/non_standalone/leetcode.lua, start)
  leetcode.should_skip = function(on_vimenter)
    -- A start on VimEnter is the plugin's `nvim leetcode.nvim`, which this config does not use. It comes only when
    -- the plugin was loaded before VimEnter, as by `nvim +Leet` (or -c Leet): the plugin's setup adds its VimEnter
    -- start, and that :Leet has started it already. A second start would mount a second menu.
    if on_vimenter then return true end
    -- (before the plugin's `tabe`: this is still the tab :Leet was run from)
    start_tab = vim.api.nvim_get_current_tabpage()
    return false, false
  end
  standalone_off = true
end

--- The tab page the last :Leet was run from, which may have been closed since; nil before the first :Leet.
---@return integer?
function M.start_tab() return start_tab end

------------------------------------------------------------------------------------------------ request guards
-- leetcode.nvim's requests go through leetcode.api.utils: curl(method, params) and handle_res(out), both called
-- through the module's table (also for its retries). plenary.curl calls back from a libuv callback, so the
-- guards are pure Lua there (errors.lua says why).

local guards_installed = false
local setup_wrapped = false

-- A pattern that matches the endpoints made from leetcode.nvim's URL template `template` ("/problems/%s/submit/"),
-- by its fixed parts only: whatever a slug or id holds, a "/" too, its request keeps its guards.
local function endpoint_pattern(template) return "^" .. vim.pesc(template):gsub("%%%%s", ".+") .. "$" end

local function matches_any(text, patterns)
  return vim.iter(patterns):any(function(pattern) return text:match(pattern) ~= nil end)
end

-- curl's extra arguments `raw` with a time limit. (A retry brings the arguments it was given back through the
-- guard, which keeps the one limit.)
local function with_max_time(raw)
  raw = vim.list_extend({}, raw or {})
  if not vim.tbl_contains(raw, "--max-time") then vim.list_extend(raw, { "--max-time", tostring(M.REQUEST_MAX_S) }) end
  return raw
end

-- `callback` of a submission, telling of an error after which it may still have been recorded.
local function noting_maybe_recorded(callback)
  return function(res, err, ...)
    if err and errors.may_have_arrived(err.status, err.code) then err.msg = err.msg .. errors.MAYBE_RECORDED end
    return callback(res, err, ...)
  end
end

-- utils.curl with the guards. A request that fails before LeetCode answers reaches its caller as an error with
-- one of errors.lua's texts (without them plenary raises inside its libuv callback, the caller never hears, and
-- the runner stays busy until Neovim restarts); a raise as the request starts does too, without its message,
-- which quotes curl's arguments, the Cookie header among them. Runs, submissions and checks of their verdict get
-- a time limit; a submission is not retried, as a submission sent twice counts twice.
local function guarded_curl(curl, judged, submit)
  return function(method, params)
    params = vim.tbl_extend("force", {}, params or {})
    local endpoint = params.endpoint or ""
    if matches_any(endpoint, judged) then params.raw = with_max_time(params.raw) end
    if endpoint:match(submit) then
      params.retry = 0
      if params.callback then params.callback = noting_maybe_recorded(params.callback) end
    end
    local callback = params.callback
    if callback then
      -- (the callback utils.curl was given expects the main loop: it wraps it itself for its own path)
      local function fail(err)
        vim.schedule(function() callback(nil, err) end)
      end
      params.on_error = function(failure) fail { code = failure.exit, msg = errors.curl_failure(failure.exit) } end
      if not pcall(curl, method, params) then fail { code = errors.START_FAILED_CODE, msg = errors.START_FAILED } end
      return
    end
    local failure
    params.on_error = function(err) failure = err.exit end
    local ran, res, err = pcall(curl, method, params)
    if failure then return nil, { code = failure, msg = errors.curl_failure(failure) } end
    -- (a failed start, or plenary's time limit for a request without a callback)
    if not ran then return nil, { code = errors.START_FAILED_CODE, msg = errors.REQUEST_FAILED } end
    -- utils.curl returns nothing only after it retried a server error: its retry without a callback drops what the
    -- retry returned (lua/leetcode/api/utils.lua, utils.curl). Its caller would show a bare "error".
    if res == nil and err == nil then return nil, { code = 0, msg = errors.SERVER_ERROR } end
    return res, err
  end
end

-- utils.handle_res with the guards: an error's text is one of errors.lua's, and a success whose body is no JSON
-- (a Cloudflare page with 200) is an error instead of a raise, which would leave the runner busy. The plugin's own
-- fields of an error (`response`, `out`) stay; nothing of ours shows them.
local function guarded_handle_res(handle_res, website)
  return function(out)
    -- Only a request without a callback gets here with a failure, as plenary's empty answer: the curl guard has
    -- its exit code. Status 0 (plenary's "no status") keeps utils.curl's retry check, which compares it, working.
    if out.exit ~= 0 then return nil, { code = errors.START_FAILED_CODE, status = 0, msg = errors.REQUEST_FAILED } end
    local handled, res, err = pcall(handle_res, out)
    if not handled then return nil, { code = 0, status = out.status, msg = errors.unreadable(out.status, website) } end
    if err and err.status then err.msg = errors.classify(err.status, out.headers, out.body, website) end
    return res, err
  end
end

local function install_guards(website)
  if guards_installed then return end
  local utils = require "leetcode.api.utils"
  local urls = require "leetcode.api.urls"
  if type(utils.curl) ~= "function" or type(utils.handle_res) ~= "function" then
    changed "its requests no longer go through leetcode.api.utils (curl, handle_res)"
  end
  for _, name in ipairs { "interpret", "submit", "check" } do
    if type(urls[name]) ~= "string" then changed "it has no URLs to run, submit and check code (leetcode.api.urls)" end
  end
  local judged = vim.tbl_map(endpoint_pattern, { urls.interpret, urls.submit, urls.check })
  utils.curl = guarded_curl(utils.curl, judged, endpoint_pattern(urls.submit))
  utils.handle_res = guarded_handle_res(utils.handle_res, website)
  guards_installed = true
end

--- Guards leetcode.nvim's requests from its next start on: honest fixed texts for failed requests (errors.lua),
--- no runner left busy by a request that failed before LeetCode answered, a time limit on runs, submissions and
--- their checks, and no retried submission. Once per Neovim, from lua/plugins/leetcode.lua: later calls do nothing.
---@param website user.leetcode.Website what the texts name for finishing on the website
function M.guard_requests(website)
  vim.validate("website.copy", website.copy, "string")
  vim.validate("website.open", website.open, "string")
  if setup_wrapped then return end
  local config = require "leetcode.config"
  if type(config.setup) ~= "function" then changed "it no longer starts with leetcode.config.setup" end
  local setup = config.setup
  -- Every start calls it through the module's table (lua/leetcode-plugins/non_standalone/leetcode.lua, start)
  -- before the menu's first request; and the request modules cannot be required before it has run once
  -- (lua/leetcode/cache/cookie.lua reads the cache directory as it is first required).
  config.setup = function(...)
    setup(...)
    install_guards(website)
  end
  setup_wrapped = true
end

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
--- session); "failed", a reason and maybe the HTTP status (the file is kept); or "timeout" when no answer came
--- within `timeout_ms`. A reason is a fixed text: never LeetCode's words, nor an error raised while the cookie was
--- in play. Only once the request guards are in place (guard_requests; they come with :Leet's start).
---@param timeout_ms integer
---@param on_done fun(answer: "ok"|"refused"|"failed"|"timeout", reason: string?, status: integer?)
function M.verify(timeout_ms, on_done)
  -- (without the guards a failure's text is the plugin's, built from LeetCode's answer)
  if not guards_installed then error("plugin.verify needs the request guards, which :Leet installs", 0) end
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
  -- (a backstop: curl has no time limit for this request, and leetcode.nvim retries a server error five times)
  timer:start(timeout_ms, 0, vim.schedule_wrap(function() answer "timeout" end))
  local started = pcall(require("leetcode.api.auth").user, function(_, err)
    if not err then
      answer "ok"
    elseif err.code == nil then
      -- Only Auth.handle (lua/leetcode/api/auth.lua) makes an error without a code, and its messages are
      -- string literals there ("Cookie expired?", ...): they hold nothing LeetCode sent.
      answer("refused", tostring(err.msg))
    else
      -- (one of errors.lua's texts: the guards have replaced the plugin's, which quotes LeetCode's answer)
      answer("failed", err.msg, err.status)
    end
  end)
  -- (the error quotes what was in play, the Cookie header among it)
  if not started then answer("failed", errors.START_FAILED) end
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
