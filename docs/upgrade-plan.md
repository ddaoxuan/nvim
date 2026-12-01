# Upgrade plan: updates, lspconfig v2, Oxc tooling

This plan runs across several sessions. Do one step at a time, then stop for review. Update the step's status and notes here before stopping.

Run `tests/run.sh` before and after every step. It must end with every case `PASS` (14 cases today). If a step changes what a case should expect, update the case in `tests/run.sh` in the same step and say why in the notes.

## Steps

### 1. Update Neovim and plugins

Status: done (2026-11-30)

- Upgrade Neovim with Homebrew (0.12.4 → 0.12.6).
- `:Lazy update` the unpinned plugins. Leave pinned plugins (`nvim-lspconfig` 1.8.0, `mason-lspconfig` 1.32.0, `rustaceanvim` ^5, `copilot.vim` 1.54.0, `grug-far` 1.6.3, `cmp-nvim-lsp` commit) for step 2 or later.
- `lazy-lock.json` is gitignored. Back it up before updating; to roll back, copy the backup over it and run `:Lazy restore`.

### 2. Migrate to nvim-lspconfig v2 and mason-lspconfig v2

Status: not started

- Rewrite `lua/dave/plugins/lsp.lua` to the `vim.lsp.config(...)` / `vim.lsp.enable(...)` API that Neovim 0.11+ provides and nvim-lspconfig v2 expects. Drop the `version = '1.8.0'` and `version = '1.32.0'` pins.
- Keep every current server (`rust_analyzer` handled by rustaceanvim, `tailwindcss`, `clangd`, `pyright`, `lua_ls`, `biome`, `vtsls`, `eslint`), the `LspAttach` keymaps, the cmp capabilities, and the rule that turns off formatting for `vtsls` and `eslint`.
- Keep Mason installing the formatters (`prettier`, `stylua`, `taplo`, `htmlbeautifier`).
- Replace the deprecated `vim.diagnostic.goto_prev` / `goto_next` with `vim.diagnostic.jump`.
- Update the LSP sections of `README.md`.

### 3. Add Oxc tooling (oxlint, oxfmt)

Status: not started. Depends on step 2.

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

Status: not started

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
