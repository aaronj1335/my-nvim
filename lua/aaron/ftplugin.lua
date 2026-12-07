--- Buffer-local maps and commands for ftplugins, each recorded in
--- `b:undo_ftplugin` as it's made, so the undo can't drift from what was set.

local M = {}

--- Append an Ex command to the buffer's `b:undo_ftplugin`.
--- @param buf integer
--- @param cmd string
function M.undo(buf, cmd)
  local prev = vim.b[buf].undo_ftplugin
  vim.b[buf].undo_ftplugin = (prev and prev ~= '') and (prev .. ' | ' .. cmd) or cmd
end

--- @param buf integer
--- @param mode string|string[] Single-letter modes, e.g. 'n' or { 'n', 'x' }.
--- @param lhs string
--- @param rhs string|function
--- @param desc string
function M.map(buf, mode, lhs, rhs, desc)
  vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = desc })
  for _, m in ipairs(type(mode) == 'table' and mode or { mode }) do
    -- Through :execute, because :unmap reads a `|` as part of the key, which
    -- would swallow the rest of the undo chain.
    M.undo(buf, ("silent! exe '%sunmap <buffer> %s'"):format(m, (lhs:gsub("'", "''"))))
  end
end

--- @param buf integer
--- @param name string
--- @param fn string|fun(opts: vim.api.keyset.create_user_command.command_args)
--- @param opts vim.api.keyset.user_command
function M.command(buf, name, fn, opts)
  vim.api.nvim_buf_create_user_command(buf, name, fn, opts)
  M.undo(buf, 'silent! delcommand -buffer ' .. name)
end

return M
