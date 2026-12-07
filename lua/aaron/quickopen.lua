--- Cmd-P Quick Open and the pickers the palette uses.
---
--- With the `fzf` binary installed, this is fzf-lua's "global" picker, which
--- behaves like VS Code's Quick Open: plain text finds files, `$` buffers,
--- `@` symbols in the current buffer, `#` workspace symbols. fzf-lua is also
--- the vim.ui.select UI.
---
--- Without fzf, nothing breaks: Quick Open falls back to Neovim's own `:find`
--- with fuzzy matching and a completion popup as you type, `$`/`@` become
--- separate palette entries, and vim.ui.select is the built-in list.

local M = {}

--- @type boolean?
local fzf_ok

--- Whether fzf-lua can be used (the plugin is installed and `fzf` is on PATH).
--- @return boolean
function M.has_fzf()
  if fzf_ok == nil then
    fzf_ok = vim.fn.executable('fzf') == 1 and (pcall(require, 'fzf-lua'))
  end
  return fzf_ok
end

-- Built-in fallback ----------------------------------------------------------

--- @type string[]?
local files_cache

--- @return string[]
local function list_files()
  local cmd
  if vim.fn.executable('rg') == 1 then
    cmd = { 'rg', '--files', '--hidden', '--glob', '!.git' }
  elseif vim.fn.executable('fd') == 1 then
    cmd = { 'fd', '--type', 'f', '--hidden', '--exclude', '.git' }
  elseif vim.fn.executable('git') == 1 and vim.fs.root(0, '.git') then
    cmd = { 'git', 'ls-files', '--cached', '--others', '--exclude-standard' }
  end
  if cmd then
    local res = vim.system(cmd, { text = true, cwd = vim.fn.getcwd() }):wait(5000)
    if res.code == 0 then
      return vim.split(res.stdout, '\n', { trimempty = true })
    end
  end
  local skip = { ['.git'] = true, ['.venv'] = true, node_modules = true, __pycache__ = true }
  local files = {}
  for name, type in vim.fs.dir('.', {
    depth = 20,
    skip = function(dir)
      return not skip[vim.fs.basename(dir)]
    end,
  }) do
    if type == 'file' then
      files[#files + 1] = name
    end
  end
  return files
end

--- 'findfunc': fuzzy-match project files (cached while the cmdline is open).
--- @param arg string
--- @return string[]
function M.find(arg)
  files_cache = files_cache or list_files()
  if arg == '' then
    return files_cache
  end
  return vim.fn.matchfuzzy(files_cache, arg)
end

local function is_find(cmdline)
  return cmdline:match('^%s*fin?d?!?%s') ~= nil
end

local function setup_fallback()
  _G.AaronFind = M.find
  vim.o.findfunc = 'v:lua.AaronFind'
  vim.o.wildmode = 'noselect:lastused,full'
  vim.o.wildoptions = 'pum,fuzzy'

  local group = vim.api.nvim_create_augroup('aaron.quickopen', { clear = true })
  vim.api.nvim_create_autocmd('CmdlineEnter', {
    group = group,
    pattern = ':',
    callback = function()
      files_cache = nil
    end,
  })
  -- Complete as you type for :find and :buffer (the Quick Open fallbacks).
  vim.api.nvim_create_autocmd('CmdlineChanged', {
    group = group,
    pattern = ':',
    callback = function()
      local line = vim.fn.getcmdline()
      if is_find(line) or line:match('^%s*b%a*!?%s') then
        vim.fn.wildtrigger()
      end
    end,
  })
  -- <CR> on `:find foo` opens the best match even if none was selected.
  vim.api.nvim_create_autocmd('CmdlineLeavePre', {
    group = group,
    pattern = ':',
    callback = function()
      local info = vim.fn.cmdcomplete_info()
      if is_find(vim.fn.getcmdline()) and info.selected == -1 and #(info.matches or {}) > 0 then
        vim.fn.setcmdline('find ' .. vim.fn.fnameescape(info.matches[1]))
      end
    end,
  })
end

-- Setup and pickers ----------------------------------------------------------

function M.setup()
  if M.has_fzf() then
    require('fzf-lua').setup({
      defaults = { file_icons = false, git_icons = false },
      files = { formatter = 'path.filename_first' },
      global = { formatter = 'path.filename_first' },
      ui_select = {},
    })
  else
    setup_fallback()
  end
end

--- Cmd-P.
function M.open()
  if M.has_fzf() then
    require('fzf-lua').global()
  else
    vim.api.nvim_feedkeys(':find ', 'n', false)
  end
end

function M.files()
  if M.has_fzf() then
    require('fzf-lua').files()
  else
    vim.api.nvim_feedkeys(':find ', 'n', false)
  end
end

function M.buffers()
  if M.has_fzf() then
    require('fzf-lua').buffers()
  else
    vim.api.nvim_feedkeys(':buffer ', 'n', false)
  end
end

--- Search the files under `:pwd` for the regex `query` with ripgrep (same
--- files as Quick Open's list) and replace the quickfix list with the matches.
--- The query is an argument to rg, never part of an Ex command line, where
--- `%` and `#` would expand to file names and `|` would end the command.
--- @param query string
--- @return integer? matches nil if rg failed (the error is shown).
function M.grep(query)
  local res = vim
    .system({ 'rg', '--vimgrep', '--hidden', '--glob', '!.git', '--', query }, { cwd = vim.fn.getcwd(), text = true })
    :wait(10000)
  -- rg exits 1 when nothing matched.
  if res.code > 1 then
    vim.notify('rg failed:\n' .. vim.trim(res.stderr or ''), vim.log.levels.ERROR)
    return nil
  end
  local lines = vim.split(res.stdout or '', '\n', { trimempty = true })
  vim.fn.setqflist({}, ' ', { title = 'rg ' .. query, lines = lines, efm = '%f:%l:%c:%m' })
  return #lines
end

function M.live_grep()
  if M.has_fzf() then
    require('fzf-lua').live_grep()
    return
  end
  vim.ui.input({ prompt = 'Search in files: ' }, function(query)
    if not query or query == '' then
      return
    end
    if vim.fn.executable('rg') == 1 then
      if not M.grep(query) then
        return
      end
    else
      vim.cmd('silent! vimgrep /' .. vim.fn.escape(query, '/') .. '/gj **')
    end
    vim.cmd('botright copen')
  end)
end

function M.document_symbols()
  if M.has_fzf() then
    require('fzf-lua').lsp_document_symbols()
  else
    vim.lsp.buf.document_symbol()
  end
end

function M.workspace_symbols()
  if M.has_fzf() then
    require('fzf-lua').lsp_live_workspace_symbols()
  else
    vim.lsp.buf.workspace_symbol()
  end
end

function M.diagnostics()
  if M.has_fzf() then
    require('fzf-lua').diagnostics_document()
  else
    vim.diagnostic.setloclist()
  end
end

return M
