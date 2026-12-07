--- :MarkdownPreview: render the buffer with pandoc (GitHub-flavored markdown,
--- standalone HTML) into the cache directory and open it in the browser.
--- Registered only when `pandoc` is on PATH.

local M = {}

--- @return string?
function M.pandoc()
  local path = vim.fn.exepath('pandoc')
  return path ~= '' and path or nil
end

--- @param buf? integer
--- @param on_done? fun(html: string) Called after the HTML is written (instead of opening it).
function M.preview(buf, on_done)
  buf = buf or vim.api.nvim_get_current_buf()
  local pandoc = M.pandoc()
  if not pandoc then
    vim.notify('MarkdownPreview: pandoc is not installed', vim.log.levels.ERROR)
    return
  end

  local file = vim.api.nvim_buf_get_name(buf)
  local name = file ~= '' and vim.fn.fnamemodify(file, ':t:r') or 'untitled'
  local dir = file ~= '' and vim.fs.dirname(file) or vim.fn.getcwd()
  local out_dir = vim.fs.joinpath(vim.fn.stdpath('cache'), 'markdown-preview')
  vim.fn.mkdir(out_dir, 'p')
  local html = vim.fs.joinpath(out_dir, name .. '.html')

  -- The page lives in the cache directory; a <base> makes relative links and
  -- images resolve against the markdown file's directory.
  local base = ('<base href="%s/">'):format(vim.uri_from_fname(dir))
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)

  vim.system({
    pandoc,
    '--from=gfm',
    '--standalone',
    '--metadata=pagetitle=' .. name,
    '--variable=header-includes:' .. base,
    '--output=' .. html,
  }, { stdin = table.concat(lines, '\n') .. '\n', cwd = dir, text = true }, vim.schedule_wrap(function(res)
    if res.code ~= 0 then
      vim.notify('pandoc failed:\n' .. vim.trim(res.stderr or ''), vim.log.levels.ERROR)
      return
    end
    if on_done then
      on_done(html)
    else
      vim.ui.open(html)
    end
  end))
end

return M
