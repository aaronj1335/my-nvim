--- :BeanDoctor [context|linked|region]: run the project's `bean-doctor` on the
--- transaction at the cursor (or the selected lines, for `region`) and show
--- the output in a scratch tab, like the VS Code extension's "doctor" command.

local project = require('aaron.project')

local M = {}

M.subcommands = { 'context', 'linked', 'region' }

--- Scratch buffers by display name, reused when the same report is rerun.
--- @type table<string,integer>
local scratch = {}

--- `<base>.<sub>.<line>.<ext>`, e.g. `main.context.42.beancount`.
--- @param file string
--- @param sub string
--- @param where string
--- @return string
function M.display_name(file, sub, where)
  local tail = vim.fs.basename(file)
  local base, ext = tail:match('^(.*)%.([^.]+)$')
  if not base then
    base, ext = tail, 'beancount'
  end
  return ('%s.%s.%s.%s'):format(base, sub, where, ext)
end

--- @param name string
--- @param lines string[]
local function show(name, lines)
  local buf = scratch[name]
  if not (buf and vim.api.nvim_buf_is_valid(buf)) then
    buf = vim.api.nvim_create_buf(false, true)
    vim.bo[buf].bufhidden = 'wipe'
    pcall(vim.api.nvim_buf_set_name, buf, name)
    scratch[name] = buf
  end
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].modified = false

  local win = vim.fn.bufwinid(buf)
  if win ~= -1 then
    vim.api.nvim_set_current_win(win)
  else
    vim.cmd(('tab sbuffer %d'):format(buf))
  end
end

--- @param opts { buf?: integer, sub?: string, line1: integer, line2: integer }
function M.run(opts)
  local buf = opts.buf or vim.api.nvim_get_current_buf()
  local sub = opts.sub ~= '' and opts.sub or 'context'
  if not vim.tbl_contains(M.subcommands, sub) then
    vim.notify(('BeanDoctor: unknown subcommand %q'):format(sub), vim.log.levels.ERROR)
    return
  end

  local env = project.env(buf)
  local exe = project.exe(env, 'bean-doctor')
  if not (env and exe) then
    vim.notify('BeanDoctor: bean-doctor is not installed in this project', vim.log.levels.ERROR)
    return
  end

  local file = vim.api.nvim_buf_get_name(buf)
  vim.api.nvim_buf_call(buf, function()
    vim.cmd('silent update')
  end)

  local main = require('aaron.beancount').main_file(env.root, file)
  local location, where
  if sub == 'region' then
    location = ('%s:%d:%d'):format(file, opts.line1, opts.line2)
    where = ('%d-%d'):format(opts.line1, opts.line2)
  else
    location = ('%s:%d'):format(file, opts.line1)
    where = tostring(opts.line1)
  end

  vim.system(
    { exe, sub, main, location },
    { text = true, cwd = env.root, env = project.process_env(env) },
    vim.schedule_wrap(function(res)
      if res.code ~= 0 then
        local msg = vim.trim((res.stderr or '') ~= '' and res.stderr or res.stdout or '')
        vim.notify(('bean-doctor %s failed:\n%s'):format(sub, msg), vim.log.levels.ERROR)
        return
      end
      show(M.display_name(file, sub, where), vim.split(res.stdout or '', '\n', { trimempty = true }))
    end)
  )
end

return M
