--- Project-local tools.
---
--- Nothing in this config installs anything. Language tools (beancount,
--- debugpy, Python language servers) are used only when they're installed in
--- the virtual environment of the project that the current file belongs to,
--- and features that need a missing tool are not registered at all.
---
--- The project environment is the nearest `.venv/` or `venv/` directory that
--- contains a `pyvenv.cfg`, searching upward from the file's directory (from
--- `:pwd` for buffers that aren't files). A relative $UV_PROJECT_ENVIRONMENT is
--- checked first. The search stops after the first directory that contains
--- `.git` (the project boundary) and never looks at $HOME or above it, so a
--- catch-all `~/.venv` doesn't count as "installed in the project".

local M = {}

local uv = vim.uv

--- @class aaron.ProjectEnv
--- @field root string Project directory (the venv's parent).
--- @field venv string Virtualenv directory.
--- @field bin string Virtualenv `bin/` directory.
--- @field python string The venv's Python interpreter.

local function venv_names()
  local names = { '.venv', 'venv' }
  local uv_env = vim.env.UV_PROJECT_ENVIRONMENT
  if uv_env and uv_env ~= '' and not vim.startswith(uv_env, '/') and not uv_env:find('^~') then
    table.insert(names, 1, uv_env)
  end
  return names
end

--- @param dir string
--- @return aaron.ProjectEnv?
function M.env_at(dir)
  for _, name in ipairs(venv_names()) do
    local venv = vim.fs.normalize(vim.fs.joinpath(dir, name))
    if uv.fs_stat(vim.fs.joinpath(venv, 'pyvenv.cfg')) then
      local bin = vim.fs.joinpath(venv, 'bin')
      return { root = dir, venv = venv, bin = bin, python = vim.fs.joinpath(bin, 'python') }
    end
  end
end

--- Directory a buffer's project search starts from.
--- @param buf integer
--- @return string
local function start_dir(buf)
  local name = vim.api.nvim_buf_get_name(buf)
  -- Skip URI-like names (term://, fugitive://, …) and buffers without a file.
  if name == '' or name:match('^%a[%w+.-]*://') then
    return vim.fn.getcwd()
  end
  return vim.fs.dirname(vim.fs.normalize(name))
end

--- The project environment for a buffer, or nil if it has none.
--- @param buf? integer Defaults to the current buffer.
--- @return aaron.ProjectEnv?
function M.env(buf)
  buf = buf or vim.api.nvim_get_current_buf()
  -- Compare resolved paths: on macOS /var and /tmp are symlinks, and a
  -- symlinked $HOME would otherwise never match and ~/.venv would count.
  local home = uv.os_homedir()
  home = home and (uv.fs_realpath(home) or home)
  local dir = start_dir(buf)
  dir = uv.fs_realpath(dir) or dir
  while dir and dir ~= '/' and dir ~= home do
    if home and vim.startswith(home, dir .. '/') then
      return nil -- an ancestor of $HOME
    end
    local env = M.env_at(dir)
    if env then
      return env
    end
    if uv.fs_stat(vim.fs.joinpath(dir, '.git')) then
      return nil -- project boundary
    end
    local parent = vim.fs.dirname(dir)
    if parent == dir then
      return nil
    end
    dir = parent
  end
end

--- Path of an executable in the environment's `bin/`, or nil.
--- @param env aaron.ProjectEnv?
--- @param name string
--- @return string?
function M.exe(env, name)
  if not env then
    return nil
  end
  local path = vim.fs.joinpath(env.bin, name)
  if uv.fs_access(path, 'X') then
    return path
  end
end

--- Whether a Python package (by import name) is installed in the environment.
--- @param env aaron.ProjectEnv?
--- @param module string
--- @return boolean
function M.has_module(env, module)
  if not env then
    return false
  end
  local pattern = vim.fs.joinpath(env.venv, 'lib', 'python*', 'site-packages', module)
  return #vim.fn.glob(pattern, true, true) > 0
end

--- Environment for processes that should run "inside" the venv.
--- @param env aaron.ProjectEnv
--- @return table<string,string>
function M.process_env(env)
  return {
    PATH = env.bin .. ':' .. (vim.env.PATH or ''),
    VIRTUAL_ENV = env.venv,
  }
end

--- An LSP `root_dir` function that activates a config only when `executable`
--- is installed in the buffer's project environment.
--- @param executable string|fun(env: aaron.ProjectEnv): boolean
--- @return fun(bufnr: integer, on_dir: fun(root?: string))
function M.lsp_root(executable)
  return function(bufnr, on_dir)
    local env = M.env(bufnr)
    if not env then
      return
    end
    local ok
    if type(executable) == 'function' then
      ok = executable(env)
    else
      ok = M.exe(env, executable) ~= nil
    end
    if ok then
      on_dir(env.root)
    end
  end
end

--- An LSP `cmd` function that runs `executable` (with `args`) from the project
--- environment found at the client's root.
--- @param executable string
--- @param args? string[]
--- @return fun(dispatchers: vim.lsp.rpc.Dispatchers, config: vim.lsp.ClientConfig): vim.lsp.rpc.PublicClient
function M.lsp_cmd(executable, args)
  return function(dispatchers, config)
    local env = assert(M.env_at(config.root_dir), 'no project environment at ' .. config.root_dir)
    local exe = assert(M.exe(env, executable), executable .. ' is not installed in ' .. env.venv)
    local cmd = { exe }
    vim.list_extend(cmd, args or {})
    return vim.lsp.rpc.start(cmd, dispatchers, {
      cwd = config.cmd_cwd or config.root_dir,
      env = vim.tbl_extend('force', M.process_env(env), config.cmd_env or {}),
      detached = config.detached,
    })
  end
end

return M
