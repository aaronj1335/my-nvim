--- Shared pieces of the Python language-server configs in lsp/.
---
--- Every server runs from the project's own environment and starts only if
--- it's installed there (e.g. `uv add --dev basedpyright ruff`). Only one type
--- checker runs per project, preferring basedpyright, then pyright, then ty;
--- ruff (lint/format) runs alongside it.

local project = require('aaron.project')

local M = {}

--- Type-checking servers in order of preference: config name -> executable.
M.type_checkers = {
  { name = 'basedpyright', exe = 'basedpyright-langserver' },
  { name = 'pyright', exe = 'pyright-langserver' },
  { name = 'ty', exe = 'ty' },
}

--- `root_dir` for a type checker: only when installed, and only if no
--- preferred type checker is installed too.
--- @param name string
--- @return fun(bufnr: integer, on_dir: fun(root?: string))
function M.type_checker_root(name)
  return project.lsp_root(function(env)
    for _, tc in ipairs(M.type_checkers) do
      if project.exe(env, tc.exe) then
        return tc.name == name
      end
    end
    return false
  end)
end

--- `on_init` that points (based)pyright at the project's interpreter.
--- @param client vim.lsp.Client
function M.set_python_path(client)
  local env = client.root_dir and project.env_at(client.root_dir)
  if env then
    client.settings = vim.tbl_deep_extend('force', client.settings or {}, {
      python = { pythonPath = env.python },
    })
    client:notify('workspace/didChangeConfiguration', { settings = client.settings })
  end
end

return M
