-- LeetCode inside Neovim. Loaded only by :Leet (not by `nvim leetcode.nvim`), leave with :Leet exit.
-- Its sign-in page has a button "Sign in (By Browser)" (b), and :Leet cookie browser does the same: either takes
-- the LeetCode session from LibreWolf's or Firefox's cookies, opening the login page when there is none
-- (lua/user/leetcode/). Nothing reads the browser unless asked. At each :Leet the plugin's cookie file is made
-- 0600. The hooks below use parts of the plugin that are not its API: run tests/run.sh leetcode before keeping
-- an update of the plugin.

---@type LazySpec
return {
  "kawre/leetcode.nvim",
  cmd = "Leet",
  dependencies = {
    "nvim-lua/plenary.nvim",
    "MunifTanjim/nui.nvim",
    "folke/snacks.nvim",
  },
  opts = {
    picker = { provider = "snacks-picker" },
    -- without this, :Leet only works in an empty session started as `nvim leetcode.nvim`
    plugins = { non_standalone = true },
    hooks = {
      enter = function() require("user.leetcode").on_enter() end,
      leave = function() require("user.leetcode").on_leave() end,
    },
  },
}
