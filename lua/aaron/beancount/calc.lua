--- :BeanCalc: evaluate the current line with python/beancalc.py (run by the
--- project's Python), rewrite it as `<line> = <result>` and copy the result
--- to the clipboard, like the VS Code extension's "calc" command.

local project = require('aaron.project')

local M = {}

--- python/beancalc.py in this config (found relative to this file, so it works
--- wherever the config lives).
--- @return string
function M.script()
  local this = debug.getinfo(1, 'S').source:sub(2)
  local root = vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(this))))
  return vim.fs.joinpath(root, 'python', 'beancalc.py')
end

--- Copy text to the system clipboard, or to the unnamed register when there's
--- no clipboard provider.
--- @param text string
--- @return string register used
local function copy(text)
  if vim.fn.has('clipboard') == 1 and pcall(vim.fn.setreg, '+', text) then
    return '+'
  end
  vim.fn.setreg('"', text)
  return '"'
end

--- @param buf? integer
--- @param lnum? integer 1-based line, defaults to the cursor line.
--- @return string? result
function M.run(buf, lnum)
  buf = buf or vim.api.nvim_get_current_buf()
  lnum = lnum or vim.api.nvim_win_get_cursor(0)[1]

  local env = project.env(buf)
  if not env then
    vim.notify('BeanCalc: no project environment', vim.log.levels.ERROR)
    return nil
  end

  local line = vim.api.nvim_buf_get_lines(buf, lnum - 1, lnum, true)[1]
  local res = vim
    .system({ env.python, '-I', M.script() }, { stdin = line .. '\n', text = true })
    :wait(10000)
  if res.code ~= 0 then
    local msg = vim.trim(res.stderr or '')
    vim.notify(msg ~= '' and msg or 'BeanCalc failed', vim.log.levels.ERROR)
    return nil
  end

  local ok, out = pcall(vim.json.decode, res.stdout)
  if not ok or type(out) ~= 'table' or type(out.line) ~= 'string' then
    vim.notify('BeanCalc: unexpected output: ' .. (res.stdout or ''), vim.log.levels.ERROR)
    return nil
  end

  vim.api.nvim_buf_set_lines(buf, lnum - 1, lnum, true, { out.line })
  local reg = copy(out.result)
  vim.api.nvim_echo({ { ('%s copied to %s'):format(out.result, reg == '+' and 'the clipboard' or 'register "') } }, false, {})
  return out.result
end

return M
