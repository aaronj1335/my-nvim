-- Python. Debugging is available only when the project has debugpy as a
-- (dev) dependency; see lua/aaron/dap.lua. Language servers are configured in
-- lsp/ and likewise start only when installed in the project.

local buf = vim.api.nvim_get_current_buf()

if require('aaron.dap').setup_buffer(buf) then
  local undo = { 'silent! delcommand -buffer Debug' }
  for _, lhs in ipairs({ '<F5>', '<S-F5>', '<F9>', '<F10>', '<F11>', '<S-F11>', '<leader>B', '<leader>R' }) do
    undo[#undo + 1] = 'silent! nunmap <buffer> ' .. lhs
  end
  vim.b.undo_ftplugin = (vim.b.undo_ftplugin and (vim.b.undo_ftplugin .. ' | ') or '')
    .. table.concat(undo, ' | ')
end
