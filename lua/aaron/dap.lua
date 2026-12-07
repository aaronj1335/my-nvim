--- Python debugging with nvim-dap and the project's own debugpy.
---
--- debugpy is never installed globally: add it to the project as a dev
--- dependency (`uv add --dev debugpy`). Python buffers whose project
--- environment has it get VS Code-style debug keys and a :Debug command;
--- other buffers get nothing. nvim-dap itself is installed by vim.pack but only
--- loaded the first time you start debugging.

local ft = require('aaron.ftplugin')
local project = require('aaron.project')

local M = {}

--- `:Debug` subcommands, in the order nvim-dap lists their configurations.
local subcommands = { 'file', 'pytest', 'attach' }

--- Debug configurations by subcommand, set when nvim-dap is first loaded.
--- @type table<string, table>?
local configs

--- nvim-dap adapter: `python -m debugpy.adapter` from the debuggee's
--- environment, or a debugpy server that's already listening (attach).
--- `-I` keeps the working directory and $PYTHON* variables off the adapter's
--- import path, so only the venv's own debugpy can run.
--- @param callback fun(adapter: table)
--- @param config table
function M.adapter(callback, config)
  if config.request == 'attach' then
    local connect = config.connect or {}
    callback({
      type = 'server',
      host = connect.host or '127.0.0.1',
      port = assert(tonumber(connect.port), 'attach needs connect.port'),
      options = { source_filetype = 'python' },
    })
    return
  end
  callback({
    type = 'executable',
    command = assert(config.python, 'no project Python'),
    args = { '-I', '-m', 'debugpy.adapter' },
    options = { source_filetype = 'python' },
  })
end

--- @return table dap module
local function load()
  if not package.loaded.dap then
    vim.cmd.packadd('nvim-dap')
  end
  local dap = require('dap')
  if configs then
    return dap
  end

  dap.adapters.python = M.adapter

  local function env()
    return project.env(0) or dap.ABORT
  end
  local function python()
    local e = env()
    return e == dap.ABORT and e or e.python
  end
  local function root()
    local e = env()
    return e == dap.ABORT and e or e.root
  end

  -- `justMyCode = false` mirrors "debugpy.debugJustMyCode": false in VS Code.
  configs = {
    file = {
      type = 'python',
      request = 'launch',
      name = 'Python: current file',
      program = '${file}',
      cwd = root,
      python = python,
      console = 'integratedTerminal',
      justMyCode = false,
    },
    pytest = {
      type = 'python',
      request = 'launch',
      name = 'Python: pytest current file',
      module = 'pytest',
      args = { '${file}' },
      cwd = root,
      python = python,
      console = 'integratedTerminal',
      justMyCode = false,
    },
    attach = {
      type = 'python',
      request = 'attach',
      name = 'Python: attach to debugpy on localhost:5678',
      connect = { host = '127.0.0.1', port = 5678 },
      justMyCode = false,
    },
  }
  dap.configurations.python = vim.tbl_map(function(sub)
    return configs[sub]
  end, subcommands)
  return dap
end

--- Whether the buffer's project environment has debugpy.
--- @param buf integer
--- @return boolean
function M.available(buf)
  return project.has_module(project.env(buf), 'debugpy')
end

--- Register buffer-local debug keys and :Debug if debugpy is available.
--- @param buf integer
--- @return boolean registered
function M.setup_buffer(buf)
  if not M.available(buf) then
    return false
  end

  local function with_dap(fn)
    local ok, dap = pcall(load)
    if not ok then
      vim.notify('nvim-dap could not be loaded: ' .. tostring(dap), vim.log.levels.ERROR)
      return
    end
    fn(dap)
  end

  local function map(lhs, fn, desc)
    ft.map(buf, 'n', lhs, function()
      with_dap(fn)
    end, desc)
  end

  -- VS Code's debug keys.
  map('<F5>', function(dap) dap.continue() end, 'Debug: start/continue')
  map('<S-F5>', function(dap) dap.terminate() end, 'Debug: stop')
  map('<F9>', function(dap) dap.toggle_breakpoint() end, 'Debug: toggle breakpoint')
  map('<F10>', function(dap) dap.step_over() end, 'Debug: step over')
  map('<F11>', function(dap) dap.step_into() end, 'Debug: step into')
  map('<S-F11>', function(dap) dap.step_out() end, 'Debug: step out')
  map('<leader>B', function(dap)
    dap.set_breakpoint(vim.fn.input('Breakpoint condition: '))
  end, 'Debug: conditional breakpoint')
  map('<leader>R', function(dap) dap.repl.toggle() end, 'Debug: toggle REPL')

  ft.command(buf, 'Debug', function(opts)
    local sub = opts.fargs[1] or 'file'
    if not vim.tbl_contains(subcommands, sub) then
      vim.notify('Debug: expected one of ' .. table.concat(subcommands, ', '), vim.log.levels.ERROR)
      return
    end
    with_dap(function(dap)
      local config = vim.deepcopy(configs[sub])
      if sub == 'attach' and opts.fargs[2] then
        local host, port = opts.fargs[2]:match('^(.-):?(%d+)$')
        if not port then
          vim.notify('Debug attach: expected [host:]port', vim.log.levels.ERROR)
          return
        end
        config.connect = { host = host ~= '' and host or '127.0.0.1', port = tonumber(port) }
        config.name = ('Python: attach to debugpy on %s:%s'):format(config.connect.host, port)
      end
      dap.run(config)
    end)
  end, {
    nargs = '*',
    complete = function(arglead, line)
      if #vim.split(line, '%s+') > 2 then
        return {}
      end
      return vim.tbl_filter(function(sub)
        return vim.startswith(sub, arglead)
      end, subcommands)
    end,
    desc = 'Debug: Python file|pytest|attach [host:]port (project debugpy)',
  })
  return true
end

return M
