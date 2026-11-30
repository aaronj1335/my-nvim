# my-nvim

My Neovim setup: a replacement for VS Code (+ VSCodeVim) for beancount ledgers,
markdown and Python, running in iTerm2. It implements the plan in
[dotfiles PR #1](https://github.com/aaronj1335/dotfiles/pull/1)
(`docs/neovim-migration.md`), as a standalone repository.

**Nothing in this config installs tools.** A feature that needs one is only
registered when the tool is there:

| Feature | Needs | Where it has to be |
|---|---|---|
| `:BeanCalc`, `:BeanDoctor` | `beancount` | the ledger project's virtualenv |
| Beancount language server (errors, completion, highlighting) | `beancount-lsp` | the ledger project's virtualenv (dev dependency) |
| Python debugging (`:Debug`, F5/F9/F10/F11) | `debugpy` | the Python project's virtualenv (dev dependency) |
| Python language servers | `basedpyright`, `pyright`, `ty` and/or `ruff` | the Python project's virtualenv (dev dependency) |
| Quick Open with prefixes, fuzzy pickers | `fzf` | PATH (without it, Quick Open falls back to a built-in fuzzy `:find`) |
| `:MarkdownPreview` | `pandoc` | PATH |
| Outline, folds, `gO` sidebar for ledgers; everything else | — | — |

## Install

```bash
brew install neovim   # 0.12 or newer; the only hard requirement
brew install fzf      # recommended: VS Code-style Quick Open
git clone git@github.com:aaronj1335/my-nvim.git ~/.config/nvim
nvim
```

The first start asks to install the plugins at the revisions pinned in
`nvim-pack-lock.json` (answer Yes). Optional: `ripgrep`/`fd` make file
listing and search faster, `pandoc` enables markdown preview.

If you keep the clone elsewhere, symlink it: `ln -sfn ~/code/my-nvim ~/.config/nvim`.

## Project-local tools

"The project" is found from the file you're editing: the nearest directory
above it with a `.venv/` or `venv/` virtualenv (a relative
`$UV_PROJECT_ENVIRONMENT` is checked first). The search stops at the first
directory containing `.git` and never uses `~/.venv`, so a tool installed
globally or in your home directory doesn't count. If you install something
while Neovim is running, reopen the file (`:e`) to pick it up.

### A beancount ledger

```bash
cd ~/finances
uv init --bare            # if it isn't a uv project yet
uv add beancount          # bean-check, bean-doctor: enables :BeanCalc, :BeanDoctor
uv add --dev beancount-lsp
```

`beancount-lsp` is a language server published on PyPI, so the whole beancount
toolchain lives in the ledger's own virtualenv. It provides diagnostics (the
beancount loader, like bean-check), account completion, hover, go to
definition, and semantic-token highlighting, which is the only beancount
highlighting this config has. It's a compiled Rust module that runs inside the
venv's Python and calls the venv's beancount for its checks. Neovim runs
`<project>/.venv/bin/beancount-lsp` and nothing else: if the project doesn't
have it, there's no server (and no colors), even if one is installed
elsewhere.

For multi-file ledgers, name the main file in the ledger repository's
`.nvim/init.lua` (a relative path is resolved against the project root), and
trust the repository (see below):

```lua
vim.g.beancount_main = 'main.beancount'
```

## Repository config (`.nvim/`) and trusted repositories

A repository can carry its own Neovim settings in `.nvim/*.lua` at its root.
They run, in name order, only if the repository's absolute path is in your
list of trusted repositories, like VS Code's trusted folders:

- `:TrustRepo [dir]` adds the repository containing `dir` (default: the
  current directory) and runs its `.nvim/` right away.
- `:UntrustRepo [dir]` removes it. Code it already ran stays in effect until
  you restart.
- `:TrustedRepos` opens the list to edit: one absolute path per line, `#`
  comments. It's at `~/.local/state/nvim/trusted-repos`, outside every
  repository (set `vim.g.trusted_repos_file` to move it).

How it decides:

- **Which repository:** the git repository (found by its `.git`) that
  contains the current directory, at startup and whenever the current
  directory changes. Each runs at most once per session.
- **Matching:** paths are compared after resolving symlinks and must match
  exactly, so trusting `~/code` doesn't trust `~/code/foo`.
- **Not trusted:** a repository with a `.nvim/` gets a one-time notice
  instead.
- **Trust is by path, not content:** whatever a trusted repository's `.nvim/`
  contains runs, including after a `git pull`.

It runs at the end of `init.lua`, before files named on the command line are
opened, so settings like `vim.g.beancount_main` take effect for them. Neovim's
own `exrc` (`.nvim.lua`, `.exrc`) is turned off, so this is the only way a
repository's code runs.

### A Python project

```bash
uv add --dev debugpy              # debugging
uv add --dev basedpyright ruff    # type checking/navigation + lint/format
```

These work like `beancount-lsp`: `lsp/basedpyright.lua`, `lsp/pyright.lua`,
`lsp/ty.lua` and `lsp/ruff.lua` are recipes for running
`<project>/.venv/bin/<server>`, and each one starts only if that file exists.
Install whichever you want in the project; the rest do nothing. If the project
has more than one type checker, only one runs: basedpyright, else pyright,
else ty. ruff runs alongside it. Type checking uses the `standard` mode (VS Code's
`python.analysis.typeCheckingMode`), and debugging steps into library code
(`justMyCode = false`, like your VS Code setting).

## Keys

Leader is `,`.

| Keys | Action |
|---|---|
| ⌘P (or `,p`) | Quick Open: files; `$` buffers, `@` symbols in this file (ledger headers), `#` workspace symbols |
| ⌘⇧P (or `,P`) | Command palette: every mapping and command with a description, plus a few curated actions |
| `,e` | File tree (netrw, 30 columns on the left) |
| `gO` | Outline: ledger headers as a sidebar (statements hidden); markdown headings |
| `za` `zM` `zR` | Folds (ledger headers) |
| `,c` | Ledger: calculate the line, copy the result (`:BeanCalc`) |
| `,d` | Ledger: `bean-doctor context` at the cursor; on a selection, `region` (`:BeanDoctor [context\|linked\|region]`) |
| `,m` | Markdown: preview in the browser (`:MarkdownPreview`) |
| F5 / ⇧F5 / F9 / F10 / F11 / ⇧F11 | Python: debug start/continue, stop, breakpoint, step over/into/out (`,B` conditional breakpoint, `,R` REPL) |
| `]d` `[d`, `<C-w>d` | Next/previous diagnostic, full message (built in) |
| `grn` `gra` `grr` `gri` | Rename, code action, references, implementation (built in) |
| `gcc` | Toggle comment (built in) |
| `U` | Redo |
| `<Space>` | Clear search highlight |
| `,y` | Yank to the macOS clipboard |
| `,b` | Alternate buffer |
| `<Tab>`/`<S-Tab>` | Move through the completion popup, `<C-y>` accepts |

Saving is automatic, like VS Code's `files.autoSave`: changed files are written
a second after you stop editing (in normal mode) and when Neovim loses focus.
Saving trims trailing whitespace, except in markdown and diffs. An autosave
leaves the cursor's line alone.

## iTerm2, zsh and git

iTerm2 sends ⌘ shortcuts to its menus, so two key mappings forward ⌘P and ⌘⇧P
to Neovim as CSI-u sequences, which Neovim reads as `<D-p>` and `<D-S-p>`.
Under Profiles → Keys → Key Mappings, add these with the action "Send Escape
Sequence", then re-export the profile to `dotfiles/home_files/iterm-settings.json`:

| Shortcut | Escape sequence | Neovim sees |
|---|---|---|
| ⌘P | `[112;9u` | `<D-p>` |
| ⌘⇧P | `[112;10u` | `<D-S-p>` |

If ⌘P still opens iTerm2's Print, reassign that menu item under System Settings
→ Keyboard → Keyboard Shortcuts → App Shortcuts. To check, run
`:lua print(vim.fn.keytrans(vim.fn.getcharstr()))` and press ⌘P. It should
print `<D-p>`.

In `~/.zshrc` (the mappings apply in every session using the profile, so make
them no-ops at the shell prompt):

```zsh
export EDITOR=nvim
export MANPAGER='nvim +Man!'   # replaces the VIMPAGER hack
alias vim=nvim

_noop() {}
zle -N _noop
bindkey '^[[112;9u' _noop      # ⌘P
bindkey '^[[112;10u' _noop     # ⌘⇧P
```

And `git config --global core.editor nvim`.

## Mouse and scrolling

iTerm2's mouse reporting is on and Neovim's default `mouse=nvi` is kept. You can
click to move the cursor or focus a split, drag to select or to resize splits,
and scroll the split under the pointer. Right-click opens a menu with LSP
actions. Pickers and the sidebars are clickable too. A drag makes a Neovim
selection, so ⌘C copies nothing: use `,y`, or hold ⌥ while dragging to get
iTerm2's own selection.

Scrolling moves whole lines. `mousescroll=ver:1` makes trackpad scrolling
fairly smooth, and `smoothscroll` scrolls long wrapped lines a screen row at a
time. Pixel-smooth scrolling needs a GUI such as Neovide, which this setup
doesn't need.

## Layout

```
init.lua                         options, keymaps, plugins (vim.pack), LSP, autocommands
nvim-pack-lock.json              plugin revisions, written by vim.pack (commit it)
lsp/beancount.lua                beancount server (the project's beancount-lsp only)
lsp/beancount_outline.lua        in-process server: ledger headers as document symbols
lsp/{basedpyright,pyright,ty,ruff}.lua   Python servers, project-local only
lua/aaron/project.lua            finds the project virtualenv and its tools
lua/aaron/trust.lua              trusted repositories: runs <repo>/.nvim/*.lua
lua/aaron/quickopen.lua          ⌘P (fzf-lua global picker, or built-in :find fallback)
lua/aaron/palette.lua            ⌘⇧P command palette
lua/aaron/beancount/outline.lua  header parser, documentSymbol server, foldexpr, gO sidebar
lua/aaron/beancount/calc.lua     :BeanCalc
lua/aaron/beancount/doctor.lua   :BeanDoctor
lua/aaron/markdown.lua           :MarkdownPreview
lua/aaron/dap.lua                Python debugging (nvim-dap + project debugpy)
lua/aaron/python_lsp.lua         shared bits of the Python server configs
after/ftplugin/*.lua             per-filetype settings, maps and commands
python/beancalc.py               the calculator (port of calculator.jison + calculate())
python/test_beancalc.py          its tests
tests/                           headless spec, pty test for ⌘P, fixtures, run.sh
editor-versions.env, renovate.json, bin/editor-update   staying up to date
```

Plugins: fzf-lua, nightfox (`nordfox`), vim-surround, vim-repeat, and
nvim-dap, which is loaded only when you start debugging. None of them builds
native code. Everything else is built in: LSP, completion (`'autocomplete'`),
markdown tree-sitter highlighting, commenting, netrw.

## Tests

```bash
tests/run.sh               # calculator tests, headless spec, ⌘P pty test
tests/run.sh --with-tools  # also the real beancount server and debugpy
```

Both use throwaway XDG directories under `$TMPDIR` (plugins are installed
there from the lockfile on the first run), so your real setup isn't touched.
The default run checks the dependency gating with an empty virtualenv and
stub tools. `--with-tools` makes a temporary virtualenv with beancount,
beancount-lsp and debugpy (needs `uv`). Neither installs anything globally.

## Staying up to date

- **Plugins:** `:lua vim.pack.update()` (or "Update plugins" in the palette)
  shows incoming changes. `:write` applies them, `:quit` discards them.
  Commit the updated `nvim-pack-lock.json`.
- **Global tools:** `editor-versions.env` pins Neovim, fzf and pandoc. The [Renovate](https://github.com/apps/renovate)
  app reads it through `renovate.json` (weekly PRs, plus a dependency
  dashboard issue). It needs installing on this repository once.
  `bin/editor-update` upgrades whichever of them Homebrew has installed, opens
  the plugin review, rewrites the pins and shows the diff.
  `bin/editor-update --dry-run` only compares installed and pinned versions.
- **Project tools** are pinned by each project's `uv.lock`.

## Security

- Modelines and `exrc` are off. A repository's `.nvim/` runs only if you've
  trusted that exact path with `:TrustRepo`.
- The plugin list is short and pinned by the lockfile, and updates are
  reviewed before they apply. fzf-lua builds `rg`/`fd`/`git` command lines from
  your queries.
- Keep `fzf` at 0.74.5 or newer.
- Language tools come from each project's lockfile, not from global installs.

## Changes from the design doc

- A standalone repository (cloned to `~/.config/nvim`) instead of
  `dotfiles/home_files/nvim`. The bootstrap symlink, zsh, git and iTerm2
  changes and the removal of the old vimrc belong in dotfiles (see above).
- Language tools are project-local, and features that need a missing tool are
  not registered. The beancount server is `beancount-lsp` from the ledger's
  virtualenv instead of Homebrew's `beancount-language-server`, with no
  fallback. `:BeanCalc` runs with the project's Python.
- Repository config comes from `.nvim/*.lua` in trusted repositories (a
  global allowlist of paths) instead of `exrc`'s `.nvim.lua`.
- Added Python support: nvim-dap with the project's debugpy, and project-local
  language servers. The doc had listed these as "add later".
- Without `fzf`, Quick Open falls back to Neovim's built-in fuzzy `:find`.
- `:BeanCalc` refuses results that would be Infinity or NaN (division by zero)
  instead of writing them into the ledger. Otherwise it matches the extension.
  It was checked against the original jison parser and decimal.js on about
  3,500 expressions.
- `beancount-lsp` doesn't color account names: only dates, numbers,
  currencies, keywords, strings and comments get colors.
