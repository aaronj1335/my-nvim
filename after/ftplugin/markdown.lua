-- Markdown. Highlighting uses the tree-sitter parser bundled with Neovim and
-- `gO` is the built-in heading outline; this adds spell checking and, when
-- pandoc is installed, :MarkdownPreview on <leader>m.

local buf = vim.api.nvim_get_current_buf()

vim.opt_local.spell = true
-- Prose: no completion popup while typing (it still works with <C-n>/<C-x>).
vim.opt_local.autocomplete = false

local undo = { 'setlocal spell< autocomplete<' }

if require('aaron.markdown').pandoc() then
  vim.api.nvim_buf_create_user_command(buf, 'MarkdownPreview', function()
    require('aaron.markdown').preview(buf)
  end, { desc = 'Markdown: preview in browser (pandoc)' })
  vim.keymap.set('n', '<leader>m', '<Cmd>MarkdownPreview<CR>', {
    buffer = buf,
    desc = 'Markdown: preview in browser (pandoc)',
  })
  vim.list_extend(undo, { 'silent! delcommand -buffer MarkdownPreview', 'silent! nunmap <buffer> <leader>m' })
end

vim.b.undo_ftplugin = (vim.b.undo_ftplugin and (vim.b.undo_ftplugin .. ' | ') or '')
  .. table.concat(undo, ' | ')
