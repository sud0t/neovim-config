-- The current tab's problem on the website, opened in the default browser (vim.ui.open): its own page, or another
-- page of it. The addresses are built from the plugin's own link of the problem, so nothing is asked of LeetCode
-- and no sign-in is needed (:Leet open needs one, which is just when an expired session sends you to the website).
-- The forms of the pages other than the problem's are LeetCode's at the time of writing, unchecked. The link comes
-- from LeetCode's answers, so only a link of the form https://leetcode.<domain>/problems/<slug>/ reaches the
-- browser: anything else opens nothing.
local plugin = require "user.leetcode.plugin"

local M = {}

-- The pages, in the order they are offered, each by the path after the problem's link.
local PAGES = {
  { name = "problem", label = "Problem", path = "" },
  { name = "editorial", label = "Editorial", path = "editorial/" },
  { name = "solutions", label = "Solutions", path = "solutions/" },
  { name = "submissions", label = "Submissions", path = "submissions/" },
}

local function page_named(name)
  local page = vim.iter(PAGES):find(function(candidate) return candidate.name == name end)
  if not page then error(("user.leetcode.pages has no page named %q"):format(name), 3) end
  return page
end

-- The form of a problem's link on the LeetCode site leetcode.nvim is set up for.
local function problem_link_pattern() return "^https://leetcode%." .. vim.pesc(plugin.domain()) .. "/problems/[%w%-]+/$" end

--- The address of the page `name` ("problem", "editorial", "solutions" or "submissions") of the problem whose page
--- is `link`, or nil when `link` is not of the form https://leetcode.<domain>/problems/<slug>/, the domain the one
--- leetcode.nvim is set up for (plugin.domain) and the slug letters, digits and "-". Raises for an unknown page.
---@param link string
---@param name string
---@return string?
function M.url(link, name)
  local page = page_named(name)
  if not link:match(problem_link_pattern()) then return nil end
  return link .. page.path
end

-- The problem open in the current tab, or nil after saying there is none.
local function current_problem()
  local tabpage = vim.api.nvim_get_current_tabpage()
  local problem = vim.iter(plugin.open_problems()):find(function(open) return open.tabpage == tabpage end)
  if not problem then vim.notify("LeetCode: no problem is open in this tab.", vim.log.levels.WARN) end
  return problem
end

local function open_page(problem, name)
  local url = M.url(problem.link, name)
  if not url then
    -- (the link is not quoted: it is made of LeetCode's answer)
    vim.notify(
      ("LeetCode: the problem's link is not of the form https://leetcode.%s/problems/<name>/, so no page is opened."):format(
        plugin.domain()
      ),
      vim.log.levels.WARN
    )
    return
  end
  local _, err = vim.ui.open(url)
  if err then vim.notify(("LeetCode: could not open %s: %s"):format(url, err), vim.log.levels.ERROR) end
end

--- Opens the page `name` (see `url`) of the current tab's problem in the browser.
---@param name string
function M.open(name)
  page_named(name)
  local problem = current_problem()
  if problem then open_page(problem, name) end
end

--- Asks which page of the current tab's problem to open in the browser, and opens it.
function M.pick()
  local problem = current_problem()
  if not problem then return end
  vim.ui.select(PAGES, {
    prompt = "Open in the browser",
    format_item = function(page) return page.label end,
  }, function(page)
    if page then open_page(problem, page.name) end
  end)
end

return M
