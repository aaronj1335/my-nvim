--- Directory-local config, VS Code "trusted folders" style.
---
--- At startup, `.nvim/*.lua` in the directory Neovim was started in runs (in
--- name order) only if that directory is listed in `trusted_directories.txt`
--- in the config directory (`~/.config` unless $XDG_CONFIG_HOME is set): one
--- absolute path per line, `#` comments. Edit that file by hand; nothing here
--- writes it.
---
--- Paths are compared after resolving symlinks and must match exactly:
--- listing a directory trusts neither its parents nor its subdirectories.
--- Trust is by path, not content: whatever a trusted directory's `.nvim/`
--- contains runs.
---
--- The same list gates project virtualenv tools (lua/aaron/project.lua).

local M = {}

--- @return string
function M.allowlist_file()
  return vim.fs.joinpath(vim.fs.dirname(vim.fn.stdpath('config')), 'trusted_directories.txt')
end

--- @param path string
--- @return string?
local function realpath(path)
  return vim.uv.fs_realpath(vim.fs.normalize(path))
end

--- Resolved paths in the allowlist; paths that don't exist are skipped.
--- @return table<string, true>
function M.trusted()
  local out = {}
  local file = M.allowlist_file()
  if vim.uv.fs_stat(file) then
    for _, line in ipairs(vim.fn.readfile(file)) do
      line = vim.trim(line)
      if line ~= '' and not vim.startswith(line, '#') then
        local real = realpath(line)
        if real then
          out[real] = true
        end
      end
    end
  end
  return out
end

--- Run `dir/.nvim/*.lua` if `dir` is trusted. An untrusted directory with a
--- `.nvim/` gets a notice instead.
--- @param dir string
--- @return boolean ran
function M.load(dir)
  local root = realpath(dir)
  local config = root and vim.fs.joinpath(root, '.nvim')
  if not config or vim.fn.isdirectory(config) == 0 then
    return false
  end

  if not M.trusted()[root] then
    vim.notify(
      ('Not running %s/: %s is not listed in %s.'):format(config, root, M.allowlist_file()),
      vim.log.levels.WARN
    )
    return false
  end

  local files = {}
  for name, type in vim.fs.dir(config) do
    if (type == 'file' or type == 'link') and name:match('%.lua$') then
      files[#files + 1] = vim.fs.joinpath(config, name)
    end
  end
  table.sort(files)
  for _, file in ipairs(files) do
    local ok, err = pcall(dofile, file)
    if not ok then
      vim.notify(('Error in %s:\n%s'):format(file, err), vim.log.levels.ERROR)
    end
  end
  return true
end

--- Load the startup directory's `.nvim/`. Called once from init.lua; a later
--- :cd doesn't load anything.
function M.setup()
  M.load(vim.fn.getcwd())
end

return M
