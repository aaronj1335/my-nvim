-- pyright, from the project environment only (`uv add --dev pyright`).
local project = require('aaron.project')
local py = require('aaron.python_lsp')

---@type vim.lsp.Config
return {
  cmd = project.lsp_cmd('pyright-langserver', { '--stdio' }),
  filetypes = { 'python' },
  root_dir = py.type_checker_root('pyright'),
  on_init = py.set_python_path,
  settings = {
    python = {
      analysis = { typeCheckingMode = 'standard', autoSearchPaths = true },
    },
  },
}
