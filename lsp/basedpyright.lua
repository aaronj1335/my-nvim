-- basedpyright, from the project environment only (`uv add --dev basedpyright`).
local project = require('aaron.project')
local py = require('aaron.python_lsp')

---@type vim.lsp.Config
return {
  cmd = project.lsp_cmd('basedpyright-langserver', { '--stdio' }),
  filetypes = { 'python' },
  root_dir = py.type_checker_root('basedpyright'),
  on_init = py.set_python_path,
  settings = {
    basedpyright = {
      -- VS Code had "python.analysis.typeCheckingMode": "standard".
      analysis = { typeCheckingMode = 'standard', autoSearchPaths = true },
    },
  },
}
