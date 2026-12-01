return {
    'stevearc/conform.nvim', -- formatter plugin
    config = function()
        local augroup = vim.api.nvim_create_augroup
        local autocmd = vim.api.nvim_create_autocmd
        local format_group = augroup('format', { clear = true })

        local conform = require('conform')

        -- Pick the formatter by project: biome in biome projects, prettier
        -- everywhere else. We run biome as a *CLI formatter* (not via its LSP)
        -- on purpose -- the CLI exits non-zero with a real error when the config
        -- is broken (e.g. a preset dep isn't installed), which conform surfaces
        -- so we can warn. The biome LSP instead silently returns no edits in that
        -- case, which is impossible to distinguish from "already formatted".
        -- Enumerating every prettier config location is fragile, so prettier is
        -- simply the fallback whenever it's not a biome project.
        local function is_biome_project(ctx)
            return vim.fs.find(
                { 'biome.json', 'biome.jsonc' },
                { upward = true, path = ctx.dirname }
            )[1] ~= nil
        end

        -- oxfmt runs only in projects that opt in: an oxfmt config file
        -- anywhere above, or `oxfmt` in the nearest package.json (it also works
        -- with no config). It wins over biome and prettier there. Projects with
        -- only a prettier config keep prettier, so their settings are respected.
        local function is_oxfmt_project(ctx)
            local opts = { upward = true, path = ctx.dirname }
            if vim.fs.find({ '.oxfmtrc.json', '.oxfmtrc.jsonc', 'oxfmt.config.ts' }, opts)[1] then
                return true
            end
            local pkg = vim.fs.find('package.json', opts)[1]
            if not pkg then
                return false
            end
            local ok, lines = pcall(vim.fn.readfile, pkg)
            return ok and table.concat(lines, '\n'):find('"oxfmt"', 1, true) ~= nil
        end

        local formatters_by_ft = {
                -- javascript = { 'biome-check' },
                -- typescript = { 'biome-check' },
                -- javascriptreact = { 'biome-check' },
                -- typescriptreact = { 'biome-check' },
                -- json = { 'biome-check' },
                -- svelte = { 'biome-check' },
                -- graphql = { 'biome-check' },
                -- css = { 'biome-check' },
                -- scss = { 'biome-check' },
                -- markdown = { 'biome-check' },
                -- terraform
                hcl = { 'packer_fmt' },
                terraform = { 'terraform_fmt' },
                tf = { 'terraform_fmt' },
                ['terraform-vars'] = { 'terraform_fmt' },

                -- oxfmt in oxfmt projects, else prettier, else biome. stop_after_first
                -- runs the first one whose condition passes: oxfmt only in oxfmt
                -- projects, prettier only outside biome projects, biome only in them.
                javascript = { 'oxfmt', 'prettier', 'biome', stop_after_first = true },
                typescript = { 'oxfmt', 'prettier', 'biome', stop_after_first = true },
                javascriptreact = { 'oxfmt', 'prettier', 'biome', stop_after_first = true },
                typescriptreact = { 'oxfmt', 'prettier', 'biome', stop_after_first = true },
                json = { 'oxfmt', 'prettier', 'biome', stop_after_first = true },
                graphql = { 'oxfmt', 'prettier', 'biome', stop_after_first = true },
                css = { 'oxfmt', 'prettier', 'biome', stop_after_first = true },
                -- biome doesn't format these
                scss = { 'oxfmt', 'prettier', stop_after_first = true },
                markdown = { 'oxfmt', 'prettier', stop_after_first = true },
                -- oxfmt 0.80 passes svelte through unformatted -- prettier only
                svelte = { 'prettier' },
                --               yaml = { 'yamlfix' },
                toml = { 'oxfmt', 'taplo', stop_after_first = true },
                html = { 'oxfmt', 'htmlbeautifier', stop_after_first = true },
                lua = { 'stylua' },
        }

        conform.setup({
            formatters = {
                -- CLI formatter (not the oxfmt LSP), like biome below, so a broken
                -- config surfaces as an error. conform prefers node_modules/.bin/oxfmt.
                oxfmt = {
                    condition = function(_, ctx)
                        return is_oxfmt_project(ctx)
                    end,
                },
                prettier = {
                    condition = function(_, ctx)
                        return not is_biome_project(ctx)
                    end,
                },
                -- We use `biome` (format-only) rather than `biome-check`
                -- (`biome check --write`, which also applies lint autofixes and
                -- reorders imports on every save). Formatting is conform's job;
                -- lint/diagnostics come from the biome LSP separately, so we
                -- don't want conform silently rewriting imports/fixes too.
                biome = {
                    condition = function(_, ctx)
                        return is_biome_project(ctx)
                    end,
                },
            },
            formatters_by_ft = formatters_by_ft,
        })

        -- Format a buffer, and -- crucially -- surface a warning instead of
        -- failing silently. conform's completion callback reports an error for
        -- every failure mode: no formatter available, biome/prettier LSP errored
        -- (e.g. config couldn't resolve because deps aren't installed), the CLI
        -- formatter crashed, etc. We pass quiet=true so conform doesn't also
        -- notify, then own a single, consistent message with a fix hint.
        -- (The one case nobody can detect is an LSP that "succeeds" but returns
        -- no edits -- that's indistinguishable from an already-formatted file.)
        local function format_buffer(bufnr)
            conform.format({
                bufnr = bufnr,
                lsp_format = 'fallback',
                async = false,
                timeout_ms = 1000,
                quiet = true,
            }, function(err)
                if not err then
                    return -- formatted fine (or nothing to do)
                end
                -- only care about filetypes we actually try to format
                if not formatters_by_ft[vim.bo[bufnr].filetype] then
                    return
                end
                -- transient race when the buffer changed mid-format; not a real failure
                if err:match('concurrent modification') then
                    return
                end
                if vim.b[bufnr].format_warned then
                    return -- nag at most once per buffer per session
                end
                vim.b[bufnr].format_warned = true
                vim.schedule(function()
                    vim.notify(
                        string.format(
                            'conform: could not format %s (%s) -- %s\nCheck :ConformInfo / :LspInfo (e.g. run `pnpm install` if a biome/prettier dep is missing).',
                            vim.fn.fnamemodify(vim.api.nvim_buf_get_name(bufnr), ':t'),
                            vim.bo[bufnr].filetype,
                            err
                        ),
                        vim.log.levels.WARN
                    )
                end)
            end)
        end

        autocmd('BufWritePre', {
            group = format_group,
            callback = function(args)
                format_buffer(args.buf)
            end,
        })

        vim.keymap.set('n', '<leader>lf', function()
            format_buffer(vim.api.nvim_get_current_buf())
        end, { desc = 'format current file' })
    end,
}
