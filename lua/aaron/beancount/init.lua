--- Shared helpers for beancount support.

local M = {}

--- The main ledger file: `vim.g.beancount_main` (usually set in the ledger
--- repository's `.nvim/init.lua`; a relative path is resolved against the project root),
--- else `fallback`.
--- @param root string Project root.
--- @param fallback? string
--- @return string?
function M.main_file(root, fallback)
  local main = vim.g.beancount_main
  if type(main) == 'string' and main ~= '' then
    main = vim.fs.normalize(main)
    if not vim.startswith(main, '/') then
      main = vim.fs.joinpath(root, main)
    end
    return main
  end
  return fallback
end

return M
