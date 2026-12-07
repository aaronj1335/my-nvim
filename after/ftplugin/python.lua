-- Python. Debugging is available only when the project has debugpy as a
-- (dev) dependency; see lua/aaron/dap.lua. Language servers are configured in
-- lsp/ and likewise start only when installed in the project.

require('aaron.dap').setup_buffer(vim.api.nvim_get_current_buf())
