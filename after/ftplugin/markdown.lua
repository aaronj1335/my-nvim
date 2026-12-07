-- Markdown. Highlighting uses the tree-sitter parser bundled with Neovim and
-- `gO` is the built-in heading outline; this adds spell checking and, when
-- pandoc is installed, :MarkdownPreview on <leader>m.

local buf = vim.api.nvim_get_current_buf()
local ft = require('aaron.ftplugin')

vim.opt_local.spell = true
-- Prose: no completion popup while typing (it still works with <C-n>/<C-x>).
vim.opt_local.autocomplete = false
ft.undo(buf, 'setlocal spell< autocomplete<')

if require('aaron.markdown').pandoc() then
  ft.command(buf, 'MarkdownPreview', function()
    require('aaron.markdown').preview(buf)
  end, { desc = 'Markdown: preview in browser (pandoc)' })
  ft.map(buf, 'n', '<leader>m', '<Cmd>MarkdownPreview<CR>', 'Markdown: preview in browser (pandoc)')
end
