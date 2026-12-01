# Upgrade plan: updates, lspconfig v2, Oxc tooling

This plan runs across several sessions. Do one step at a time, then stop for review. Update the step's status and notes here before stopping.

Run `tests/run.sh` before and after every step. It must end with every case `PASS` (19 cases today). Each LSP case lists servers that must attach and servers that must not. If a step changes what a case should expect, update the case in `tests/run.sh` in the same step and say why in the notes.

## Steps

### 1. Update Neovim and plugins

Status: done (2026-11-30)

- Upgrade Neovim with Homebrew (0.12.4 → 0.12.6).
- `:Lazy update` the unpinned plugins. Leave pinned plugins (`nvim-lspconfig` 1.8.0, `mason-lspconfig` 1.32.0, `rustaceanvim` ^5, `copilot.vim` 1.54.0, `grug-far` 1.6.3, `cmp-nvim-lsp` commit) for step 2 or later.
- `lazy-lock.json` was gitignored at the time (it's committed since step 4). Back it up before updating; to roll back, copy the backup over it and run `:Lazy restore`.

### 2. Migrate to nvim-lspconfig v2 and mason-lspconfig v2

Status: done (2026-11-30)

- Rewrite `lua/dave/plugins/lsp.lua` to the `vim.lsp.config(...)` / `vim.lsp.enable(...)` API that Neovim 0.11+ provides and nvim-lspconfig v2 expects. Drop the `version = '1.8.0'` and `version = '1.32.0'` pins.
- Keep every current server (`rust_analyzer` handled by rustaceanvim, `tailwindcss`, `clangd`, `pyright`, `lua_ls`, `biome`, `vtsls`, `eslint`), the `LspAttach` keymaps, the cmp capabilities, and the rule that turns off formatting for `vtsls` and `eslint`.
- Keep Mason installing the formatters (`prettier`, `stylua`, `taplo`, `htmlbeautifier`).
- Replace the deprecated `vim.diagnostic.goto_prev` / `goto_next` with `vim.diagnostic.jump`.
- Update the LSP sections of `README.md`.

### 3. Add Oxc tooling (oxlint, oxfmt)

Status: done (2026-11-30)

Decisions made:
- **oxlint** runs as a language server through nvim-lspconfig v2's `oxlint` config (`oxlint --lsp`, project-local binary first). It attaches only in projects with an `.oxlintrc.json`, next to eslint/biome.
- **oxfmt** runs through conform as a CLI formatter, matching how biome runs (a broken config fails loudly instead of returning no edits). It runs only in projects that opt in with an oxfmt config (`.oxfmtrc.json`, `.oxfmtrc.jsonc`, `oxfmt.config.ts`). Order: oxfmt project → oxfmt, biome project → biome, otherwise prettier. Projects with only a prettier config keep prettier, so their settings are respected.
- Mason installs `oxlint` and `oxfmt` as fallbacks when a project doesn't have them locally.
- Add fixture projects and cases to `tests/run.sh`: oxlint diagnostics, `:LspOxlintFixAll`, and oxfmt formatting in an oxfmt project.

Facts checked on 2026-11-30:
- Oxc's editor docs say editors use `oxlint --lsp` and `oxfmt --lsp` from the project, and show `vim.lsp.enable('oxlint')` / `vim.lsp.enable('oxfmt')` plus a conform example with `oxfmt`.
- nvim-lspconfig 1.8.0's `oxlint` config starts `oxc_language_server`, not `oxlint --lsp`, so the old config can't be used as is. The latest nvim-lspconfig has `lsp/oxlint.lua` and `lsp/oxfmt.lua`.
- The installed conform.nvim already has `oxfmt` and `oxlint` formatters.
- Mason registry: `oxlint` 1.95.0, `oxfmt` 0.80.0 (npm had 1.96.0 and 0.81.0).

### 4. Optional follow-ups

Status: done (2026-11-30)

- `brew install tree-sitter-cli`, so the treesitter `FileType` autocmd can install new parsers.
- Bump `copilot.vim` (1.54.0 → latest) and `rustaceanvim` (^5 → latest; only matters once a Rust toolchain is installed).
- Consider committing `lazy-lock.json`, so a fresh clone gets the tested plugin versions.

## Notes

Add a dated note per session: what changed, test results, anything left open.

### 2026-11-30: step 1

- Added `tests/run.sh` (with `tests/lsp_check.lua`, `tests/fmt_check.lua`). Baseline before updating: 14/14 PASS.
- Neovim 0.12.4 → 0.12.6 (Homebrew).
- `:Lazy update` moved 11 unpinned plugins: conform.nvim, crates.nvim, gitsigns.nvim, gruvbox, nvim-cmp, nvim-lint, nvim-treesitter, nvim-treesitter-textobjects, nvim-web-devicons, telescope.nvim, tokyonight.nvim. Pinned plugins didn't move.
- Lock file before the update: `$TMPDIR/lazy-lock.before-update.json`. It's outside the repo, so it's lost if `$TMPDIR` is cleared.
- gitsigns' breaking changes (`show()` opens HEAD; Neovim ≥ 0.11 required) don't affect this config, which uses only `prev_hunk`, `next_hunk`, `preview_hunk`, `stage_hunk`, `undo_stage_hunk` and `reset_hunk`. All still exist.
- After updating: 14/14 PASS. Startup on a git file: gitsigns attaches, treesitter highlights, textobjects load, no errors or messages.

### 2026-11-30: step 2

- `lsp.lua` now uses `vim.lsp.config()` + mason-lspconfig v2 `automatic_enable`. nvim-lspconfig is at v2.13.0+, and mason-lspconfig is past v2.3.0. Both mason plugins moved to `mason-org/*`, and `cmp.lua` no longer lists them as dependencies.
- Behaviour changes in v2 that the config overrides to keep the old behaviour:
  - mason-lspconfig v2 enables every installed Mason package with a server config, which started `stylua` as a language server. The enable list is now explicit (the `servers` table minus `rust_analyzer`). This also matters for step 3: installing `oxfmt` with Mason won't start its language server unless it's added to `servers`.
  - lspconfig v2's `tailwindcss` attaches in any `.git` root. `root_dir` is overridden to the old rule (tailwind/postcss config, or `tailwindcss` in `package.json`).
- On Neovim 0.12, nvim-lspconfig defines no `:Lsp*` commands (the built-in `:lsp` replaces them). `<leader>rs` now runs `:lsp restart`.
- `vim.diagnostic.goto_*` became `vim.diagnostic.jump` with `on_jump` opening the float. (`float = true` is deprecated in 0.12, and its removal is planned for 0.14.)
- Dropped the old `biome` override (`cmd`/`filetypes` were passed as `settings`, so they did nothing). v2's default uses the project-local biome and attaches only with a biome config.
- `tests/`: the harness now waits for the expected servers instead of the first client (Copilot's `node` client attaches first). Cases gained a "must not attach" column (lua: `stylua`; ts: `tailwindcss,biome,eslint`; biome/eslint: `tailwindcss`).
- Results: 14/14 PASS, attach times 61–342 ms. Also checked by hand: `<C-n>` jumps and opens the float, `<leader>rs` restarts the client, `:checkhealth vim.deprecated` reports nothing.
- Left open: `:checkhealth vim.lsp` warns about unknown filetypes in lspconfig's default lists (for example `c.doxygen`, `ejs`). They're harmless and come from upstream.

### 2026-11-30: step 3

- **oxlint:** added to `servers` in `lsp.lua`, through lspconfig v2's `oxlint` config. The default `root_dir` calls `on_dir(nil)` when it finds no oxlint marker, and Neovim then starts oxlint rootless in every JS/TS buffer. The "must not attach" check caught that. `lsp.lua` now wraps the upstream `root_dir` and only starts the server when a root is found, keeping upstream's markers (`.oxlintrc.json(c)`, `oxlint.config.ts`, `oxlint`/`vite-plus` in `package.json`, Vite+ `vite.config.ts`).
- **oxfmt:** runs through conform with an `is_oxfmt_project` condition: an oxfmt config file above the file, or `"oxfmt"` in the nearest `package.json`. The `package.json` check is an addition to the plan, because oxfmt works without a config. Vite+ `vite.config.ts` doesn't count, since every Vite project has one. oxfmt comes first with `stop_after_first` for JS/TS, JSON, GraphQL, CSS, SCSS, Markdown, TOML and HTML.
- **Svelte stays on prettier:** oxfmt 0.80 returned Svelte input unchanged. YAML and other new filetypes weren't mapped, so non-oxfmt projects don't get "No formatters available" warnings.
- **Mason:** `oxlint` installs through mason-lspconfig, and `oxfmt` through the formatter list. oxfmt's language server stays disabled, thanks to the explicit enable list from step 2.
- **Headless installs:** mason-lspconfig skips `ensure_installed` in headless Neovim, and only enables servers Mason has installed. Added `tests/mason_install.lua`, which `run.sh` runs first. It waits on `is_installing()` as well, because `is_installed()` turned true mid-install and exiting aborted the install.
- **Tests:** an `oxc` fixture with local `oxlint`/`oxfmt` and `no-console` + `no-var` rules, a new "command that must change the buffer" column, and four oxfmt format cases (config file, `package.json` only; both use Mason's oxfmt). `oxlint` was added to the "must not attach" lists for the ts, biome and eslint projects.
- **Results:** 19/19 PASS. Checked by hand: the oxc project runs `node_modules/.bin/oxlint --lsp`, and `:LspOxlintFixAll` turns `var` into `const`.
- **Left open:**
  - Mason's oxlint (1.95.0) and oxfmt (0.80.0) trail npm (1.96.0, 0.81.0). Projects use their own versions, so this only affects the fallback.
  - Type-aware linting (`tsgolint`) wasn't tested.

### 2026-11-30: step 4

- `brew install tree-sitter-cli` (0.27.2). Checked: opening a `.go` file with no Go parser downloaded, compiled and installed it, and highlighting started with no errors.
- `copilot.vim` stays at 1.54.0 for now. It was pinned on purpose in `0a24e09 chore: pin copilot version`, with no reason given, so ask before bumping it (latest is v1.59.0).
- `rustaceanvim` ^5 (v5.26.0) vs latest v9.2.2. The breaking changes are: v6 drops Neovim 0.10, `tools.edition` and `rust-analyzer.json`, and stops auto-registering client capabilities; v7 drops ra-multiplex; v8 drops `.vscode/settings.json` support; v9 drops Neovim 0.11. `config.get_codelldb_adapter` still exists. Untestable here: no `cargo`/`rustc`.
- Possible existing issue: `rust/main.lua` sets `vim.g.rustaceanvim` in `config` of a plugin lazy-loaded on `ft=rust`, which is probably too late for rustaceanvim to read it. It's harmless today, because codelldb isn't installed and that code returns early.
- `lazy-lock.json` is still gitignored, waiting on a decision.
- Decisions (2026-11-30): bump copilot.vim, bump rustaceanvim now, commit `lazy-lock.json`.
- copilot.vim 1.54.0 → 1.59.0. Copilot wasn't signed in on this machine before or after: 1.54.0 and 1.59.0, run side by side from a throwaway copy, both report "You are not signed into GitHub". 1.59.0 doesn't attach its `node` client to buffers while you're signed out (1.54.0 did). Sign in with `:Copilot setup`.
- rustaceanvim ^5 → ^9 (v9.2.2). `vim.g.rustaceanvim` moved from `config` to `init`, as a function, so it's set before the plugin loads and the codelldb check runs on the first Rust buffer. rustaceanvim v9 merges `vim.lsp.config['*']`, so rust-analyzer keeps the cmp capabilities. Checked without a Rust toolchain: on a standalone `.rs` file the config function runs (the codelldb warning appears), `:RustLsp` exists, rust-analyzer attaches in standalone mode and reports no Cargo workspace, and there are no Lua errors. Not checked: anything that needs `cargo` (a real workspace, DAP).
- `lazy-lock.json` removed from `.gitignore` and committed, at the revisions this step's 19/19 PASS run used.
- Results: 19/19 PASS.
