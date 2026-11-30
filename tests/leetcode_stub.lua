-- What the LeetCode tests (tests/leetcode*.lua) share: the refusal to run outside tests/run.sh, the fixture
-- secrets and the check that none reached a text, and LeetCode itself as a stand-in behind plenary.curl, so that
-- no request leaves Neovim. A test loads it by a path relative to itself, once:
--   local stub = dofile(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)) .. "/leetcode_stub.lua")
-- It is a helper, not a test: tests/run.sh does not run it.
local M = {}

local uv = vim.uv

--- Whether `text` holds `piece` (plain text, not a pattern).
function M.has(text, piece) return type(text) == "string" and text:find(piece, 1, true) ~= nil end
local has = M.has

--- Ends Neovim with an error unless tests/run.sh started the test `name`, with cache and data directories of
--- its own (<a new temporary directory>/<name>/{cache,data}): with any others, leetcode.nvim's cookie file and
--- solutions directory may be the user's real ones.
---@param name string
function M.refuse_outside_run_sh(name)
  local cache_home, data_home = vim.env.XDG_CACHE_HOME, vim.env.XDG_DATA_HOME
  local function in_scratch()
    if not (cache_home and data_home) then return false end
    local scratch = vim.fs.dirname(cache_home)
    local real_scratch, temp = uv.fs_realpath(scratch), uv.fs_realpath(uv.os_tmpdir())
    return vim.fs.basename(scratch) == name
      and vim.fs.basename(cache_home) == "cache"
      and data_home == scratch .. "/data"
      and vim.fn.stdpath "cache" == cache_home .. "/nvim"
      and vim.fn.stdpath "data" == data_home .. "/nvim"
      and real_scratch ~= nil
      and temp ~= nil
      and vim.startswith(real_scratch, temp .. "/")
  end
  if not in_scratch() then
    io.stderr:write(
      ("tests/%s.lua writes leetcode.nvim's files in Neovim's cache and data directories: run it as\n"):format(name)
        .. ("  tests/run.sh %s\nwhich gives it directories of its own\n"):format(name)
    )
    vim.cmd "cq"
  end
end

------------------------------------------------------------------------------------------------------ secrets

local secrets = {}

--- `value`, noted as a secret: `leaked` finds it in any text.
---@param value string
---@return string
function M.secret(value)
  secrets[#secrets + 1] = value
  return value
end

--- What the stand-in puts where a real answer could carry something private (bodies, headers, curl's stderr):
--- no text of ours may quote it.
M.MARK = M.secret "stand-in-private-mark"

--- A description of the first secret found in `texts`, or nil.
---@param texts string[]
---@return string?
function M.leaked(texts)
  for _, text in ipairs(texts) do
    for _, value in ipairs(secrets) do
      if has(text, value) then return ("%q holds %q"):format(text, value) end
    end
  end
end

--- What Neovim's :messages holds.
---@return string
function M.messages() return vim.api.nvim_exec2("messages", { output = true }).output end

------------------------------------------------------------------------------------------------------ fixtures

local OK_BODY = [[{"data":{"userStatus":{"id":1,"name":"stand-in","username":"stand-in","is_signed_in":true,]]
  .. [["is_premium":false,"is_verified":true,"session_id":1}}}]]
local REFUSED_BODY = [[{"data":{"userStatus":{"id":null,"is_signed_in":false,"is_premium":false,]]
  .. [["is_verified":false,"session_id":null}}}]]
local NAMELESS_BODY = [[{"data":{"userStatus":{"id":1,"is_signed_in":true,"is_premium":false,]]
  .. [["is_verified":true,"session_id":1}}}]]

--- The problem the stand-in serves, with the fields of leetcode.nvim's question query (lua/leetcode/api/queries.lua):
--- a description with plain text, <code>, <strong> and <sup>, snippets for python3, python (Python 2) and cpp.
M.QUESTION = {
  id = "1",
  frontend_id = "1",
  title = "Two Sum",
  title_slug = "two-sum",
  is_paid_only = false,
  difficulty = "Easy",
  likes = 7,
  dislikes = 3,
  category_title = "Algorithms",
  content = "<p>Given an array of integers <code>nums</code>&nbsp;and an integer <code>target</code>, return "
    .. "<em>indices of the two numbers such that they add up to <code>target</code></em>.</p>\n\n"
    .. "<p>You may assume that each input would have <strong>exactly one solution</strong>.</p>\n\n"
    .. '<p>&nbsp;</p>\n<p><strong class="example">Example 1:</strong></p>\n\n'
    .. "<pre>\n<strong>Input:</strong> nums = [2,7,11,15], target = 9\n<strong>Output:</strong> [0,1]\n</pre>\n\n"
    .. "<p>&nbsp;</p>\n<p><strong>Constraints:</strong></p>\n\n"
    .. "<ul>\n\t<li><code>2 &lt;= nums.length &lt;= 10<sup>4</sup></code></li>\n</ul>\n",
  mysql_schemas = {},
  data_schemas = {},
  code_snippets = {
    {
      lang = "Python3",
      lang_slug = "python3",
      code = "class Solution:\n    def twoSum(self, nums: List[int], target: int) -> List[int]:\n        ",
    },
    {
      lang = "Python",
      lang_slug = "python",
      code = 'class Solution(object):\n    def twoSum(self, nums, target):\n        """\n        :type nums: '
        .. 'List[int]\n        :rtype: List[int]\n        """\n        ',
    },
    {
      lang = "C++",
      lang_slug = "cpp",
      code = "class Solution {\npublic:\n    vector<int> twoSum(vector<int>& nums, int target) {\n        \n    }\n};",
    },
  },
  testcase_list = { "[2,7,11,15]\n9", "[3,2,4]\n6" },
  meta_data = vim.json.encode {
    name = "twoSum",
    params = { { name = "nums", type = "integer[]" }, { name = "target", type = "integer" } },
    ["return"] = { type = "integer[]", size = 2 },
  },
  ac_rate = 55.5,
  stats = vim.json.encode {
    totalAccepted = "1",
    totalSubmission = "2",
    totalAcceptedRaw = 1,
    totalSubmissionRaw = 2,
    acRate = "50.0%",
  },
  hints = { "Try a hash map." },
  topic_tags = { { name = "Array", slug = "array" } },
  similar = { { difficulty = "Medium", title_slug = "3sum", title = "3Sum", paid_only = false } },
}

--- The problem-list entry leetcode.nvim's picker gives `Question(entry):mount()` for M.QUESTION (the fields of
--- lua/leetcode/api/utils.lua, normalize_problems), with `status`.
---@param status? "ac"|"notac"|"todo"
function M.problem_entry(status)
  return {
    status = status or "todo",
    id = 1,
    frontend_id = M.QUESTION.frontend_id,
    title = M.QUESTION.title,
    title_cn = "",
    title_slug = M.QUESTION.title_slug,
    link = "https://leetcode.com/problems/two-sum/",
    paid_only = false,
    ac_rate = 55.5,
    difficulty = "Easy",
    starred = false,
    topic_tags = {},
  }
end

---------------------------------------------------------------------------------------------------- stand-in

-- Ways of answering that are no answer: never ("silent"; a request without a callback then hits plenary's own
-- time limit, as "timeout" does), later when the test says so ("held"), plenary's error on a failed start
-- ("raise"), and plenary's time limit on a request without a callback ("timeout").
local MODES = { silent = true, held = true, raise = true, timeout = true }
local UNANSWERED = { status = 400, body = [[{"error":"stand-in"}]] }

--- The kind of a request, which `says` is keyed by: "auth" and "question" for those GraphQL queries, "graphql"
--- for the others, "interpret", "submit" and "check" for running code, and the endpoint itself for the rest.
local function kind_of(endpoint, body)
  if endpoint == "/graphql/" then
    if has(body, "globalData") then return "auth" end
    if has(body, "question(titleSlug") then return "question" end
    return "graphql"
  end
  if endpoint:match "^/problems/.+/interpret_solution/$" then return "interpret" end
  if endpoint:match "^/problems/.+/submit/$" then return "submit" end
  if endpoint:match "^/submissions/detail/.+/check/$" then return "check" end
  return endpoint
end

-- curl's command line as plenary.job would quote it in an error: the headers, the Cookie among them, included.
local function command_line(method, url, opts)
  local args = { "curl", "-sSL", "-X", method:upper() }
  for name, value in pairs(opts.headers or {}) do
    vim.list_extend(args, { "-H", ("%s: %s"):format(name, value) })
  end
  vim.list_extend(args, opts.raw or {})
  args[#args + 1] = url
  return table.concat(args, " ")
end

---@class leetcode_stub.Request
---@field method string
---@field url string
---@field endpoint string
---@field kind string see kind_of
---@field body any what leetcode.nvim passed as the body (a JSON string, or the path of a file)
---@field cookie string? the Cookie header
---@field raw string[]? curl's extra arguments
---@field async boolean the request has a callback
---@field on_error boolean the request has plenary's on_error

---@class leetcode_stub.LeetCode
---@field answers table<string, table|fun(req: leetcode_stub.Request): any> named answers: { status, body, headers? } for an HTTP answer, { fail = <curl exit code> } for a curl failure (plenary calls `on_error`, or raises without it), or a function of the request giving one
---@field says table<string, any> by request kind: the name of an answer or of a mode, an answer, or a function of the request giving one of those; a kind not there gets HTTP 400
---@field requests leetcode_stub.Request[] every request, in order
---@field held fun(answer: any)[] how to answer each "held" request, in order
---@field callback_errors string[] errors raised while the stand-in called back (plenary's error for a curl failure without on_error, or a call that a libuv callback may not make)
---@field curl_jobs table[] curl processes plenary.job was asked to start (it refuses them)
---@field question table the problem the "question" answer serves (a copy of M.QUESTION)

local installed = false

--- Puts the stand-in in place of every request function of plenary.curl's table (leetcode.nvim calls them
--- through it), and makes plenary.job refuse to start curl. Answers come as plenary gives them: a callback or
--- `on_error` from a libuv callback, where Neovim's non-fast API raises (the stand-in records that in
--- `callback_errors`); a request without a callback gets its answer returned, or raises as plenary does.
---@return leetcode_stub.LeetCode
function M.install()
  assert(not installed, "the LeetCode stand-in is installed once per test")
  installed = true
  ---@type leetcode_stub.LeetCode
  local lc = {
    says = { auth = "ok" },
    requests = {},
    held = {},
    callback_errors = {},
    curl_jobs = {},
    question = vim.deepcopy(M.QUESTION),
  }
  lc.answers = {
    ok = { status = 200, body = OK_BODY },
    refused = { status = 200, body = REFUSED_BODY },
    ["403"] = { status = 403, body = [[{"error":"x"}]] },
    nameless = { status = 200, body = NAMELESS_BODY },
    question = function() return { status = 200, body = vim.json.encode { data = { question = lc.question } } } end,
  }

  local function resolve(spec, req)
    if spec == nil then return UNANSWERED end
    if type(spec) == "function" then return resolve(spec(req), req) end
    if type(spec) == "string" then
      if MODES[spec] then return spec end
      return resolve(assert(lc.answers[spec], "the LeetCode stand-in has no answer named " .. spec), req)
    end
    return spec
  end

  -- Calls `fn` from a libuv timer callback, as plenary calls back from its uv check handle; returns whether it
  -- has run.
  local function from_libuv(fn)
    local done = false
    local timer = assert(uv.new_timer())
    timer:start(0, 0, function()
      timer:close()
      local ran, err = xpcall(fn, debug.traceback)
      if not ran then
        lc.callback_errors[#lc.callback_errors + 1] = tostring(err)
        -- (at once: a test that then times out waiting would not reach its check of callback_errors)
        io.stderr:write(("the LeetCode stand-in's callback raised: %s\n"):format(err))
      end
      done = true
    end)
    return function() return done end
  end

  local function finish(req, opts, answer)
    if answer.fail then
      local failure = {
        message = ("%s %s - curl error exit_code=%s stderr=%s"):format(req.method, req.url, answer.fail, M.MARK),
        stderr = M.MARK,
        exit = answer.fail,
      }
      local done = from_libuv(function()
        if opts.on_error then return opts.on_error(failure) end
        error(failure.message)
      end)
      -- (plenary waits for a request without a callback, and then returns an empty answer)
      if not req.async then assert(vim.wait(5000, done, 1), "the stand-in's curl failure was not delivered") end
      return {}
    end
    local out = { exit = 0, status = answer.status, headers = answer.headers or {}, body = answer.body }
    if not req.async then return out end
    from_libuv(function() opts.callback(out) end)
    return {}
  end

  local curl = require "plenary.curl"
  for _, method in ipairs { "get", "post", "put", "patch", "delete", "head", "request" } do
    curl[method] = function(url, opts)
      if type(url) == "table" then
        opts, url = url, url.url
      end
      opts = opts or {}
      ---@type leetcode_stub.Request
      local req = {
        method = method,
        url = url,
        endpoint = url:match "^https://leetcode%.com(/.*)$" or url,
        body = opts.body,
        cookie = (opts.headers or {}).Cookie,
        raw = opts.raw,
        async = opts.callback ~= nil,
        on_error = opts.on_error ~= nil,
      }
      req.kind = kind_of(req.endpoint, req.body)
      lc.requests[#lc.requests + 1] = req
      local answer = resolve(lc.says[req.kind], req)
      -- plenary.job's error on a failed start quotes curl's arguments, the Cookie header among them
      if answer == "raise" then error("Failed to spawn process: " .. vim.inspect(opts.headers)) end
      if answer == "timeout" or (answer == "silent" and not req.async) then
        error(("'%s' was unable to complete in 10000 ms"):format(command_line(method, url, opts)))
      end
      if answer == "silent" then return {} end
      if answer == "held" then
        assert(req.async, "the stand-in holds only a request with a callback")
        lc.held[#lc.held + 1] = function(spec) finish(req, opts, resolve(spec, req)) end
        return {}
      end
      return finish(req, opts, answer)
    end
  end

  -- and should a request get past that, plenary.job starts no curl
  local Job = require "plenary.job"
  local job_new = Job.new
  ---@diagnostic disable-next-line: duplicate-set-field
  Job.new = function(self, opts)
    if type(opts) == "table" and opts.command == "curl" then
      lc.curl_jobs[#lc.curl_jobs + 1] = opts
      error("a test starts no curl", 0)
    end
    return job_new(self, opts)
  end

  --- The requests of `kind` (see `says`), in order.
  ---@param kind string
  ---@return leetcode_stub.Request[]
  function lc.of(kind)
    return vim.tbl_filter(function(req) return req.kind == kind end, lc.requests)
  end

  --- Answers the oldest "held" request with `answer` (as `says` takes it).
  function lc.release(answer) assert(table.remove(lc.held, 1), "no request is held")(answer) end

  return lc
end

return M
