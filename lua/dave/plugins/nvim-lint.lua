return {
    'mfussenegger/nvim-lint', -- complementary to lsp, where just lsp is not enough or linter works better
    config = function()
        local augroup = vim.api.nvim_create_augroup
        local autocmd = vim.api.nvim_create_autocmd
        local lint_group = augroup('lint', { clear = true })
        local lint = require('lint')

        lint.linters_by_ft = {
            -- JS/TS diagnostics now come from the `eslint` LSP (see lsp.lua),
            -- which attaches only in projects with an eslint config. Kept here
            -- commented so it's easy to fall back to the CLI linter if needed.
            -- javascript = { 'eslint_d' },
            -- typescript = { 'eslint_d' },
            -- javascriptreact = { 'eslint_d' },
            -- typescriptreact = { 'eslint_d' },
        }

        autocmd('BufWritePre', {
            group = lint_group,
            callback = function()
                lint.try_lint()
            end,
        })

        vim.keymap.set('n', '<leader>ll', function()
            lint.try_lint()
        end, { desc = 'lint current file' })
    end,
}
