-- In-process "server" that provides the `*`-header outline of a ledger as
-- document symbols (see lua/aaron/beancount/outline.lua). No external
-- dependencies, so it attaches to every beancount buffer. Without a root, one
-- client is shared by all ledgers.

---@type vim.lsp.Config
return {
  cmd = function(dispatchers)
    return require('aaron.beancount.outline').server(dispatchers)
  end,
  filetypes = { 'beancount' },
}
