--- AstroLSP's two keys for signature help in normal mode run this instead of `vim.lsp.buf.signature_help()`,
--- which shows nothing unless the cursor is between the parentheses of a call (user/signature_help.lua).
local function signature_help()
  return {
    function() require("user.signature_help").show() end,
    desc = "Signature help",
    cond = "textDocument/signatureHelp",
  }
end

---@type LazySpec
return {
  "AstroNvim/astrolsp",
  ---@type AstroLSPOpts
  opts = {
    formatting = {
      -- Go's convention; every other filetype is formatted by hand
      format_on_save = { enabled = true, allow_filetypes = { "go" } },
    },
    config = {
      -- ruff logs its routine INFO/WARN messages to stderr, which ends up in lsp.log as errors
      ruff = { init_options = { settings = { logLevel = "error" } } },
      -- the same for clangd (it logs every request, tens of thousands of lsp.log lines per session) and taplo
      clangd = { cmd = { "clangd", "--log=error" } },
      taplo = {
        cmd_env = { RUST_LOG = "error" },
        -- taplo treats a file without a workspace folder as excluded ("this document has been excluded", no
        -- formatting): a TOML file outside a git repository gets its own directory as the root.
        root_dir = function(bufnr, on_dir)
          local root = vim.fs.root(bufnr, { ".taplo.toml", "taplo.toml", ".git" })
          local name = vim.api.nvim_buf_get_name(bufnr)
          on_dir(root or (name ~= "" and vim.fs.dirname(name)) or vim.fn.getcwd())
        end,
      },
    },
    handlers = {
      -- mason-lspconfig starts every installed server, and the stylua package has a language server mode: Lua
      -- would be formatted twice, since the lua pack already runs stylua through none-ls
      stylua = false,
    },
    autocmds = {
      -- ghost text with the parameters (and defaults) still missing from the call under the cursor
      signature_ghost = {
        cond = "textDocument/signatureHelp",
        {
          event = { "CursorMovedI", "TextChangedI" },
          desc = "Update signature ghost text",
          callback = function(args) require("user.signature_ghost").schedule(args.buf) end,
        },
        {
          event = { "InsertLeave", "BufLeave" },
          desc = "Clear signature ghost text",
          callback = function(args) require("user.signature_ghost").clear(args.buf) end,
        },
      },
    },
    mappings = {
      n = {
        ["<Leader>lh"] = signature_help(),
        gK = signature_help(),
        -- one key for both kinds of ghost text in a call, off at startup: the parameters still missing, and the
        -- server's inlay hints (`file=` before an argument), which <Leader>uh and <Leader>uH switch alone
        ["<Leader>uG"] = {
          function()
            local on = require("user.signature_ghost").toggle()
            vim.lsp.inlay_hint.enable(on)
            vim.notify("Signature ghost text and inlay hints " .. (on and "enabled" or "disabled"))
          end,
          desc = "Toggle signature ghost text and inlay hints",
          cond = "textDocument/signatureHelp",
        },
        -- `vim.lsp.codelens.run()` asks again and fails on rust-analyzer's "content modified": run the lens
        -- already on screen, and ask only when none is cached.
        ["<Leader>lL"] = {
          function()
            local bufnr = vim.api.nvim_get_current_buf()
            local row = vim.api.nvim_win_get_cursor(0)[1] - 1
            local candidates = {}
            for _, item in ipairs(vim.lsp.codelens.get { bufnr = bufnr }) do
              if item.lens.range.start.line == row and item.lens.command then
                local client = vim.lsp.get_client_by_id(item.client_id)
                if client then table.insert(candidates, { client = client, lens = item.lens }) end
              end
            end
            if #candidates == 0 then return vim.lsp.codelens.run() end
            local function run(candidate) candidate.client:exec_cmd(candidate.lens.command, { bufnr = bufnr }) end
            if #candidates == 1 then return run(candidates[1]) end
            vim.ui.select(candidates, {
              prompt = "Code lenses: ",
              kind = "codelens",
              format_item = function(candidate) return candidate.lens.command.title end,
            }, function(candidate)
              if candidate then run(candidate) end
            end)
          end,
          desc = "LSP CodeLens run",
          cond = "textDocument/codeLens",
        },
      },
      i = {
        ["<M-s>"] = {
          function() require("user.signature_ghost").accept() end,
          desc = "Insert signature ghost text / next placeholder",
          cond = "textDocument/signatureHelp",
        },
      },
    },
  },
}
