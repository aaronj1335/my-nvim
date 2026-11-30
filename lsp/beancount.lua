-- Beancount language server: diagnostics, completion, semantic-token
-- highlighting (the only beancount highlighting in this config).
--
-- Starts only when the ledger's project environment has beancount installed
-- (its `bean-check`). The server is, in order of preference:
--   1. `beancount-lsp` installed in that environment (`uv add --dev beancount-lsp`),
--   2. `beancount-language-server` on PATH (e.g. `brew install beancount-language-server`),
--      pointed at the project's Python so bean-check runs against the project's beancount.
--
-- The main ledger file comes from `vim.g.beancount_main` (set it in the ledger
-- root's `.nvim.lua`; relative paths are resolved against the project root),
-- falling back to the file that started the server.

local project = require('aaron.project')

--- Files that triggered a server start, by project root (for the fallback above).
--- @type table<string,string>
local opened_from = {}

--- @param env aaron.ProjectEnv
--- @return { kind: 'beancount-lsp'|'beancount-language-server', cmd: string[] }?
local function server(env)
  local local_lsp = project.exe(env, 'beancount-lsp')
  if local_lsp then
    return { kind = 'beancount-lsp', cmd = { local_lsp } }
  end
  local global = vim.fn.exepath('beancount-language-server')
  if global ~= '' then
    return { kind = 'beancount-language-server', cmd = { global, '--stdio' } }
  end
end

---@type vim.lsp.Config
return {
  filetypes = { 'beancount' },

  root_dir = function(bufnr, on_dir)
    local env = project.env(bufnr)
    if env and project.exe(env, 'bean-check') and server(env) then
      local file = vim.api.nvim_buf_get_name(bufnr)
      if file ~= '' and not opened_from[env.root] then
        opened_from[env.root] = file
      end
      on_dir(env.root)
    end
  end,

  cmd = function(dispatchers, config)
    local env = assert(project.env_at(config.root_dir))
    local srv = assert(server(env), 'no beancount language server found')
    local proc_env = project.process_env(env)
    -- beancount-language-server's checker looks for Python here first.
    proc_env.BEANCOUNT_LSP_PYTHON = env.python
    return vim.lsp.rpc.start(srv.cmd, dispatchers, {
      cwd = config.root_dir,
      env = proc_env,
      detached = config.detached,
    })
  end,

  before_init = function(params, config)
    local env = assert(project.env_at(config.root_dir))
    local srv = assert(server(env))
    local main = require('aaron.beancount').main_file(config.root_dir, opened_from[config.root_dir])
    if srv.kind == 'beancount-lsp' then
      -- This server rejects a missing or non-object initializationOptions.
      params.initializationOptions = main and { root_file = main } or vim.empty_dict()
    else
      params.initializationOptions = {
        journal_file = main,
        bean_check = { python_cmd = env.python },
      }
    end
  end,
}
