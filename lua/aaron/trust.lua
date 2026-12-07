--- Repository-local config, VS Code "trusted folders" style.
---
--- `<repo>/.nvim/*.lua` runs (in name order) only if the repository's
--- absolute path is listed in a global allowlist file, one path per line.
--- Trust is by path, not by content: once a repository is trusted, whatever
--- its `.nvim/` contains runs, including after a `git pull`.
---
--- Paths are compared after resolving symlinks and must match exactly; a
--- trusted directory doesn't trust repositories inside it. The repository is
--- the one containing the current directory, found by its `.git`; this runs
--- at startup and when the current directory changes, at most once per
--- repository per session.

local M = {}

--- @type table<string, true>
local seen = {}

--- @return string
function M.allowlist_file()
  return vim.g.trusted_repos_file or vim.fs.joinpath(vim.fn.stdpath('state'), 'trusted-repos')
end

--- @param path string
--- @return string?
local function realpath(path)
  return vim.uv.fs_realpath(vim.fs.normalize(path))
end

--- Resolved paths in the allowlist; missing paths are skipped.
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

--- The resolved root of the git repository containing `dir`.
--- @param dir? string Defaults to the current directory.
--- @return string?
function M.repo_root(dir)
  local root = vim.fs.root(dir or vim.fn.getcwd(), '.git')
  return root and realpath(root)
end

--- @param root string
--- @return string[]
local function scripts(root)
  local dir = vim.fs.joinpath(root, '.nvim')
  local files = {}
  for name, type in vim.fs.dir(dir) do
    if (type == 'file' or type == 'link') and name:match('%.lua$') then
      files[#files + 1] = vim.fs.joinpath(dir, name)
    end
  end
  table.sort(files)
  return files
end

--- Run the `.nvim/` scripts of the repository containing `dir`, if it's
--- trusted. Untrusted repositories with a `.nvim/` get a one-time notice.
--- @param dir? string
--- @return boolean ran
function M.load(dir)
  local root = M.repo_root(dir)
  if not root or seen[root] or vim.fn.isdirectory(vim.fs.joinpath(root, '.nvim')) == 0 then
    return false
  end
  seen[root] = true

  if not M.trusted()[root] then
    vim.notify(
      ('Not running %s/.nvim/: the repository is not trusted (:TrustRepo to trust it).'):format(root),
      vim.log.levels.WARN
    )
    return false
  end

  for _, file in ipairs(scripts(root)) do
    local ok, err = pcall(dofile, file)
    if not ok then
      vim.notify(('Error in %s:\n%s'):format(file, err), vim.log.levels.ERROR)
    end
  end
  return true
end

--- @param root string resolved path
--- @param add boolean
local function update_allowlist(root, add)
  local file = M.allowlist_file()
  local lines = vim.uv.fs_stat(file) and vim.fn.readfile(file) or {}
  local kept = vim.tbl_filter(function(line)
    local entry = vim.trim(line)
    return entry == '' or vim.startswith(entry, '#') or realpath(entry) ~= root
  end, lines)
  if add then
    kept[#kept + 1] = root
  end
  vim.fn.mkdir(vim.fs.dirname(file), 'p')
  vim.fn.writefile(kept, file)
end

--- @param arg string
--- @return string?
local function root_for(arg)
  local root = M.repo_root(arg ~= '' and arg or nil)
  if not root then
    vim.notify('Not inside a git repository: ' .. (arg ~= '' and arg or vim.fn.getcwd()), vim.log.levels.ERROR)
  end
  return root
end

function M.setup()
  vim.api.nvim_create_user_command('TrustRepo', function(opts)
    local root = root_for(opts.args)
    if root then
      update_allowlist(root, true)
      seen[root] = nil
      M.load(root)
    end
  end, { nargs = '?', complete = 'dir', desc = 'Trust this repository: run its .nvim/*.lua' })

  vim.api.nvim_create_user_command('UntrustRepo', function(opts)
    local root = root_for(opts.args)
    if root then
      update_allowlist(root, false)
      vim.notify(('Untrusted %s (anything it already ran stays until you restart).'):format(root))
    end
  end, { nargs = '?', complete = 'dir', desc = 'Stop trusting this repository' })

  vim.api.nvim_create_user_command('TrustedRepos', function()
    vim.fn.mkdir(vim.fs.dirname(M.allowlist_file()), 'p')
    vim.cmd.split(vim.fn.fnameescape(M.allowlist_file()))
  end, { desc = 'Edit the list of trusted repositories' })

  vim.api.nvim_create_autocmd('DirChanged', {
    group = vim.api.nvim_create_augroup('aaron.trust', { clear = true }),
    pattern = 'global',
    callback = function()
      M.load()
    end,
  })

  M.load()
end

return M
