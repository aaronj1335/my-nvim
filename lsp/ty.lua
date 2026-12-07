-- ty (Astral's type checker), from the project environment only
-- (`uv add --dev ty`). It finds the project's .venv by itself.
local project = require('aaron.project')
local py = require('aaron.python_lsp')

---@type vim.lsp.Config
return {
  cmd = project.lsp_cmd('ty', { 'server' }),
  filetypes = { 'python' },
  root_dir = py.type_checker_root('ty'),
}
