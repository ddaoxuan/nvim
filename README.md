# Neovim Config

Current as of 2026-11-30. This README reflects the active Lua config in this repo.

## Quick Start

```bash
git clone <this-repo> ~/.config/nvim
nvim
```

On first start, `lazy.nvim` bootstraps automatically.

Useful commands:
- `:Lazy sync` / `:Lazy update`
- `:Mason`
- `:checkhealth`, or `:checkhealth vim.lsp` for language servers
- `tests/run.sh`: headless smoke tests for language servers and formatting (see `docs/upgrade-plan.md`)

`lazy.nvim` settings:
- auto-check updates enabled (`checker.enabled = true`)
- checker notifications disabled
- change-detection notifications disabled

## Layout

```text
~/.config/nvim/
├── init.lua
├── lazy-lock.json          (plugin revisions, committed)
├── lua/dave/
│   ├── core/
│   │   ├── init.lua
│   │   ├── keymaps.lua
│   │   └── autocmds.lua
│   ├── lazy.lua
│   └── plugins/
│       ├── cmp.lua
│       ├── colorscheme.lua
│       ├── comment.lua
│       ├── conform.lua
│       ├── copilot.lua
│       ├── fugitive.lua
│       ├── gitsigns.lua
│       ├── grug-far.lua
│       ├── gx.lua
│       ├── harpoon.lua
│       ├── lsp.lua
│       ├── nvim-lint.lua
│       ├── render-markdown.lua
│       ├── rust/main.lua
│       ├── snacks.lua
│       ├── telescope.lua
│       ├── treesitter.lua
│       ├── vim-surround.lua
│       ├── which-key.lua
│       └── zen.lua
└── undo/                   (undo history)
```

## Core Editor Settings

Leader keys:
- `mapleader = ' '`
- `maplocalleader = ' '`

Global options:

| Option | Value |
|---|---|
| `guicursor` | `''` |
| `termguicolors` | `true` |
| `autoindent` | `true` |
| `softtabstop` / `tabstop` / `shiftwidth` | `4` |
| `expandtab` | `true` |
| `ai` / `si` / `smarttab` | `true` |
| `breakindent` | `true` |
| `ignorecase` / `smartcase` | `true` |
| `updatetime` | `50` |
| `timeout` | `true` |
| `timeoutlen` | `300` in core, overridden to `100` by `which-key` |
| `colorcolumn` | `'80'` |
| `signcolumn` | `'yes'` |
| `scrolloff` | `8` |
| `undofile` | `true` |
| `undodir` | `stdpath('config') .. '/undo'` |
| `backupskip` | `'/tmp/*,/private/tmp/*'` |
| `number` / `relativenumber` | `true` |
| `hlsearch` | `false` |
| `incsearch` | `true` |
| `shell` | `'zsh'` |
| `netrw_browse_split` | `0` |
| `netrw_banner` | `0` |
| `netrw_winsize` | `25` |
| `netrw_nogx` | `1` (set by `gx.nvim`) |
| `editorconfig` | `true` |

Autocmds:
- `TextYankPost`: highlight yank (`IncSearch`, `40ms`).
- `BufReadPost` on `.env*`: set `filetype=sh`.
- `BufWritePre`: format with `conform` (`lsp_format = 'fallback'`, `timeout_ms = 1000`). If formatting fails, it warns once per buffer.
- `BufWritePre`: run `nvim-lint`.
- `LspAttach`: register LSP-local keymaps.

## Tooling Settings

### LSP

Managed by `mason.nvim` + `mason-lspconfig.nvim` v2 + `nvim-lspconfig` v2, using Neovim's `vim.lsp.config()` / `vim.lsp.enable()`.
`nvim-lspconfig` provides each server's defaults (`lsp/<name>.lua`). `lsp.lua` merges its overrides on top with `vim.lsp.config()`.
`mason-lspconfig` installs every configured server and enables exactly that list (`automatic_enable`), minus `rust_analyzer`. Other Mason packages that have a server config, such as `stylua`, aren't started as language servers.

Configured servers:
- `rust_analyzer` (installed, but not enabled, so Rust is handled by `rustaceanvim`)
- `tailwindcss`, attaching only in projects with a tailwind/postcss config or `tailwindcss` in `package.json`. lspconfig v2's default also attaches in any `.git` root; this config overrides `root_dir` to stop that.
- `clangd`
- `pyright`
- `lua_ls` with `Lua.diagnostics.globals = { 'vim' }`
- `biome` (diagnostics in biome projects)
- `vtsls` (TypeScript/JavaScript navigation: definition, references, hover)
- `eslint` (diagnostics and code actions, attaches only in projects with an eslint config)
- `oxlint` (`oxlint --lsp`: diagnostics and code actions, plus `:LspOxlintFixAll`, which applies every safe fix in the buffer)
  - attaches only in projects with `.oxlintrc.json`, `.oxlintrc.jsonc`, `oxlint.config.ts`, `oxlint`/`vite-plus` in `package.json`, or a Vite+ `vite.config.ts` with a `lint` field
  - lspconfig's default would also start it rootless everywhere; `lsp.lua` wraps its `root_dir` to stop that
  - uses the project's `node_modules/.bin/oxlint` when present, otherwise Mason's
  - type-aware linting turns on when `tsgolint` is installed and `.oxlintrc.json` mentions `typescript`

`vtsls` and `eslint` have their formatting capability turned off on attach, so conform owns formatting. `oxfmt` isn't enabled as a language server on purpose: it formats through conform.

Mason also installs the formatters conform uses, if they're missing: `prettier`, `stylua`, `taplo`, `htmlbeautifier`, `oxfmt`.

mason-lspconfig only enables servers Mason has installed, and it skips `ensure_installed` in headless Neovim. A new server is installed on the next normal start, and `tests/run.sh` installs everything first.

Mason UI icons:
- installed: `✓`
- pending: `➜`
- uninstalled: `✗`

Every server gets `cmp_nvim_lsp.default_capabilities()` through `vim.lsp.config('*', ...)`.

On Neovim 0.12, nvim-lspconfig defines no `:Lsp*` commands. Use the built-in `:lsp` command (`:lsp restart`, `:lsp stop`, `:lsp enable`), and `:checkhealth vim.lsp` in place of `:LspInfo`.

### Completion (`nvim-cmp`)

Mappings:
- `<C-k>` previous item
- `<C-j>` next item
- `<C-Space>` trigger completion
- `<C-q>` abort
- `<C-y>` confirm (`select = true`)

Configured sources:
- `nvim_lsp`
- `luasnip`
- `buffer`, shown only when `nvim_lsp` and `luasnip` have no results

Installed completion dependencies also include:
- `cmp-buffer`, `cmp-path`, `cmp-cmdline`, `cmp_luasnip`, `LuaSnip`
- `cmp-nvim-lsp` pinned to commit `39e2eda76828d88b773cc27a3f61d2ad782c922d`

### Formatting (`conform.nvim`)

Format on save is enabled.

Formatters are picked per project. An **oxfmt project** has `.oxfmtrc.json`, `.oxfmtrc.jsonc` or `oxfmt.config.ts` anywhere above the file, or `oxfmt` in the nearest `package.json`. A **biome project** has `biome.json`/`biome.jsonc` above the file. oxfmt wins when a project is both.

| Filetype(s) | Formatter |
|---|---|
| `javascript`, `typescript`, `javascriptreact`, `typescriptreact`, `json`, `graphql`, `css` | `oxfmt` in oxfmt projects, `biome` in biome projects, otherwise `prettier` |
| `scss`, `markdown` | `oxfmt` in oxfmt projects, otherwise `prettier` (skipped in biome projects) |
| `svelte` | `prettier` (oxfmt 0.80 passes Svelte through unformatted) |
| `hcl` | `packer_fmt` |
| `terraform`, `tf`, `terraform-vars` | `terraform_fmt` |
| `toml` | `oxfmt` in oxfmt projects, otherwise `taplo` |
| `html` | `oxfmt` in oxfmt projects, otherwise `htmlbeautifier` |
| `lua` | `stylua` |

`oxfmt` runs as a CLI formatter, like biome, so a broken config shows up as an error. It uses the project's `node_modules/.bin/oxfmt` when present, otherwise Mason's. Projects with only a prettier config keep prettier, so their settings are respected. YAML and other filetypes without a formatter outside oxfmt projects aren't mapped, so saving them never warns "No formatters available".

Manual format keymap: `<leader>lf`.

### Linting (`nvim-lint`)

Lint on save is enabled, but no linters are configured. JS/TS diagnostics come from the `eslint` and `biome` language servers. The `eslint_d` entries in `nvim-lint.lua` are commented out as a fallback.

Manual lint keymap: `<leader>ll`.

### Treesitter

Uses the `main` branch of `nvim-treesitter` and `nvim-treesitter-textobjects`.

Parsers ensured:
- `c`, `cpp`, `lua`, `python`, `rust`, `javascript`, `typescript`, `tsx`, `json`, `vim`, `vimdoc`, `jsdoc`

Neovim ships `markdown`, `markdown_inline`, `c`, `lua`, `query`, `vim` and `vimdoc` parsers, so those work without building.

Enabled:
- highlight, started by a `FileType` autocmd
- textobjects select + move
- parser auto-install: the `FileType` autocmd installs a missing parser, then starts highlighting. Building a parser needs the `tree-sitter` CLI (`brew install tree-sitter-cli`).

Textobject keymaps:
- select: `af`, `if`, `ac`, `ic`, `aa`, `ia`
- move: `)`, `}`, `(`, `{`, `ga`, `gA`

## Plugin Settings (Active)

### Search / Navigation
- `nvim-lua/plenary.nvim`
- `nvim-telescope/telescope.nvim`
  - `rg --smart-case` defaults
  - `oldfiles` limited to current cwd
  - file browser extension: `theme = 'ivy'`
  - loads extensions: `fzf`, `file_browser`, `search_dir_picker`
  - `<leader>sf` excludes: `.git`, `node_modules`, `.next`, `dist`, `build`, `.nx`, `.yarn`, `coverage`
  - `<leader>sD` directory picker excludes: `node_modules`, `.next`, `dist`, `.vercel`, `build`, `.nx`, `.yarn`, `coverage`
- `nvim-telescope/telescope-file-browser.nvim`
- `nvim-telescope/telescope-fzf-native.nvim` (builds with `make` when available)
- `smilovanovic/telescope-search-dir-picker.nvim`
- `ThePrimeagen/harpoon` (branch `harpoon2`)
- `MagicDuck/grug-far.nvim` version `1.6.3`
- `chrishrb/gx.nvim`
  - opens with macOS `open --background`
  - search fallback engine: `google`
  - handlers enabled: `plugin`, `github`, `brewfile`, `package_json`, `search`, `go`, custom Rust crate handler for `Cargo.toml`

### LSP / Coding
- `neovim/nvim-lspconfig` (v2, unpinned)
- `mason-org/mason.nvim`
- `mason-org/mason-lspconfig.nvim` (v2, unpinned)
- `hrsh7th/nvim-cmp`
- `stevearc/conform.nvim`
- `mfussenegger/nvim-lint`
- `nvim-treesitter/nvim-treesitter`
- `nvim-treesitter/nvim-treesitter-textobjects`
- `numToStr/Comment.nvim` + `JoosepAlviste/nvim-ts-context-commentstring`
- `tpope/vim-surround`
- `nvim-tree/nvim-web-devicons`

### Git
- `tpope/vim-fugitive`
- `lewis6991/gitsigns.nvim`

### UI / Theme / Focus
- `folke/tokyonight.nvim` (configured colorscheme is `rose-pine-moon`)
- theme dependencies installed: `rose-pine/neovim`, `morhetz/gruvbox`, `sainnhe/everforest`, `rebelot/kanagawa.nvim`, `bettervim/yugen.nvim`, `datsfilipe/vesper.nvim`
- `folke/which-key.nvim`
- `folke/zen-mode.nvim`

### Rust
- `mrcjkb/rustaceanvim` (`version = '^9'`, lazy on `ft=rust`). `vim.g.rustaceanvim` is set in `init`, as a function, so it exists before the plugin loads and is evaluated on the first Rust buffer. rust-analyzer gets the cmp capabilities from `vim.lsp.config('*')`.
- `rust-lang/rust.vim` (`rustfmt_autosave = true`)
- `saecki/crates.nvim` (enabled on `ft=toml`, integrates with cmp)

`rustaceanvim` expects CodeLLDB at:
- `stdpath('data') .. '/mason/packages/codelldb/extension/adapter/codelldb'`
- `stdpath('data') .. '/mason/packages/codelldb/extension/lldb/lib/liblldb.dylib'`

If CodeLLDB is missing, Rust DAP setup is skipped with a warning when the first Rust buffer opens.

`rust-analyzer` needs a Rust toolchain (`cargo`, `rustc`) on `PATH`, for example from `rustup`.

### Markdown
- `MeanderingProgrammer/render-markdown.nvim` (lazy on `ft=markdown`)
  - renders headings, lists, tables, code blocks and links inline; the line under the cursor shows raw markdown
  - `code.border = 'thin'`, so the closing code fence stays visible and `snacks.image` can draw mermaid charts below it
- `folke/snacks.nvim`, with only the `image` module enabled
  - draws images and `mermaid` code blocks inline in markdown, using the Kitty graphics protocol
  - in Rex (`TERM_PROGRAM=rex`), sets `SNACKS_KITTY=1` so snacks treats Rex as Kitty
  - needs ImageMagick (`brew install imagemagick`) for all images, and `mmdc` (`npm i -g @mermaid-js/mermaid-cli`) for mermaid
  - LaTeX math needs `tectonic` or `pdflatex`, which aren't set up

### Copilot
- `github/copilot.vim` (plugin spec sets `version = '1.59.0'`)
- sign in once with `:Copilot setup`. Credentials live in `~/.config/github-copilot/auth.db`.
- once you're signed in, its language server appears in `:checkhealth vim.lsp` as a client named `node`. While you're signed out, 1.59.0 doesn't attach it to buffers.

## Keymaps

`<leader>` is `<Space>`.

### Core

| Mode | Key | Action |
|---|---|---|
| `n,v` | `<Space>` | No-op (reserve leader) |
| `n` | `dw` | Delete word backwards |
| `n` | `ss` | Horizontal split |
| `n` | `sv` | Vertical split |
| `n` | `<C-a>` | Select all |
| `n` | `sh` / `sk` / `sj` / `sl` | Move between windows |
| `n` | `<C-d>` / `<C-u>` | Half-page down/up, centered |
| `n` | `n` / `N` | Next/prev search result, centered |
| `n` | `<C-j>` / `<C-k>` | Quickfix next/prev |
| `n` | `<leader>oq` | Toggle quickfix window |
| `n` | `<C-h>` / `<C-l>` | Location list next/prev |
| `n` | `<leader>ol` | Toggle location list |
| `v` | `J` / `K` | Move selection down/up |
| `x` | `<leader>p` | Paste without replacing unnamed register |
| `n,v` | `<leader>y` | Yank to system clipboard |

### LSP (buffer-local on attach)

| Key | Action |
|---|---|
| `gd` | Go to definition |
| `gr` | References |
| `gI` | Go to implementation |
| `<leader>D` | Type definition |
| `K` | Hover |
| `<leader>rn` | Rename |
| `<C-p>` / `<C-n>` | Diagnostic prev/next, with a float (`vim.diagnostic.jump`) |
| `<leader>e` | Diagnostic float |
| `<leader>q` | Diagnostics to location list |
| `<leader>rs` | `:lsp restart` |

### Telescope

| Key | Action |
|---|---|
| `<leader>?` | Recent files |
| `gp` | Peek definition (no jump) |
| `<leader><space>` | Buffers |
| `<C-g>` | Git files |
| `<leader>sh` | Help tags |
| `<leader>fw` | Grep current word |
| `<leader>sg` | Live grep (includes hidden, excludes `.git`) |
| `<leader>sd` | Diagnostics picker |
| `<leader>fm` | Man pages |
| `<leader>fr` | LSP references picker |
| `<leader>sf` | Find files (hidden, custom excludes) |
| `<leader>fe` | File browser at current file dir |
| `<leader>sD` | Pick a directory, then live grep |
| `<leader>st` | Colorscheme picker |

Telescope prompt mappings:
- insert + normal: `<C-a>` toggle all selections
- insert: `<C-k>`/`<C-j>` move selection
- insert: `<C-h>`/`<C-l>` scroll preview up/down one line
- insert: `<C-q>` send selected items to quickfix and open quickfix

File browser extension mappings (`normal` mode):
- `N`: create
- `h`: parent directory

File browser launch options on `<leader>fe`:
- `path = current file directory`
- `select_buffer = true`
- `respect_git_ignore = false`
- `no_ignore = true`
- `no_ignore_parent = true`
- `hidden = true`
- `grouped = true`
- `previewer = true`
- `initial_mode = 'normal'`

### Git

| Key | Action |
|---|---|
| `<leader>gs` | `:G stash` |
| `<leader>gp` | `:G stash pop` |
| `<leader>gc` | `:G commit` |
| `<leader>ga` | `:Gwrite` |
| `<leader>gb` | `:G blame` |
| `<leader>gd` | `:Gdiff` |
| `<leader>gv` | `:Gvdiffsplit!` |
| `<leader>gl` | `:G log` |
| `<leader>gr` | `:G rebase -i` |
| `<leader>hh` | Previous hunk |
| `<leader>hl` | Next hunk |
| `<leader>hp` | Preview hunk |
| `<leader>hs` | Stage hunk |
| `<leader>hu` | Undo stage hunk |
| `<leader>hr` | Reset hunk |

Gitsigns symbols:
- add: `+`
- change: `~`
- delete: `_`
- topdelete: `‾`
- changedelete: `~`

### Search / Replace / Utility

| Mode | Key | Action |
|---|---|---|
| `n` | `<leader>lf` | Format current buffer (`conform`) |
| `n` | `<leader>ll` | Lint current buffer (`nvim-lint`) |
| `n` | `<leader>sr` | Open grug-far |
| `n` | `<leader>sw` | Grug-far prefilled with current word |
| `v` | `<leader>sr` | Grug-far with visual selection |
| `n,x` | `gx` | Open link / handler target |

### Harpoon

| Key | Action |
|---|---|
| `<M-a>` | Add file |
| `<M-e>` | Toggle menu |
| `<M-1>` / `<M-2>` / `<M-3>` / `<M-4>` | Jump to slot 1-4 |

### Zen Mode

| Key | Action |
|---|---|
| `<leader>gz` | Zen width 110, `wrap=false`, `number=true`, `relativenumber=true` |
| `<leader>gZ` | Zen width 80, `wrap=false`, `number=false`, `relativenumber=false`, `colorcolumn=0` |

### Markdown

| Key | Action |
|---|---|
| `<leader>mp` | Toggle render-markdown in the current buffer |

## Notes

- `lazy-lock.json` is committed, so a fresh clone installs the plugin revisions `tests/run.sh` last passed with. After `:Lazy update`, run the tests and commit the lock file. `:Lazy restore` goes back to the committed revisions.
- Mason installs the language servers and the `prettier`, `stylua`, `taplo`, `htmlbeautifier` and `oxfmt` formatters. `htmlbeautifier` is a Ruby gem, so it needs `ruby` and `gem`.
- This setup also expects external tools that Mason doesn't install: `git`, `rg`, `fd`, `make` (for `telescope-fzf-native`), `node`/`npm` (for Mason's JS packages and Copilot), `tree-sitter` (to build parsers), `terraform` (for `terraform_fmt`) and `packer` (for `packer_fmt`).
