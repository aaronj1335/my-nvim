-- Beancount language server: diagnostics, completion, semantic-token
-- highlighting (the only beancount highlighting in this config).
--
-- Runs `beancount-lsp` from the ledger's project virtualenv
-- (`uv add --dev beancount-lsp`), and only from there: if the project doesn't
-- have it, no server starts. Nothing on PATH is ever used.
--
-- The main ledger file comes from `vim.g.beancount_main` (set it in the ledger
-- repository's `.nvim/init.lua`; relative paths are resolved against the
-- project root), else the file that started the server.

local project = require('aaron.project')

--- Files that started a server, by project root (the main-file default above).
--- @type table<string,string>
local opened_from = {}

---@type vim.lsp.Config
return {
  filetypes = { 'beancount' },

  root_dir = function(bufnr, on_dir)
    local env = project.env(bufnr)
    if not project.exe(env, 'beancount-lsp') then
      return
    end
    local file = vim.api.nvim_buf_get_name(bufnr)
    if file ~= '' and not opened_from[env.root] then
      opened_from[env.root] = file
    end
    on_dir(env.root)
  end,

  cmd = project.lsp_cmd('beancount-lsp'),

  before_init = function(params, config)
    local main = require('aaron.beancount').main_file(config.root_dir, opened_from[config.root_dir])
    -- The server rejects a missing or non-object initializationOptions.
    params.initializationOptions = main and { root_file = main } or vim.empty_dict()
  end,
}
