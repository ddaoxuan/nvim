return {
    'neovim/nvim-lspconfig',
    dependencies = {
        'mason-org/mason.nvim',
        'mason-org/mason-lspconfig.nvim',
    },

    config = function()
        local augroup = vim.api.nvim_create_augroup
        local autocmd = vim.api.nvim_create_autocmd
        local lsp_group = augroup('lsp', {})

        -- Server overrides, merged over nvim-lspconfig's defaults in its lsp/<name>.lua.
        -- Every server listed here is installed by Mason and enabled, except
        -- rust_analyzer, which rustaceanvim starts itself.
        local servers = {
            rust_analyzer = {},
            tailwindcss = {
                -- lspconfig v2 also attaches in any .git root (for Tailwind v4 without a
                -- config file). Only attach in projects that use Tailwind: a tailwind or
                -- postcss config, or `tailwindcss` in package.json (true for v4 too).
                root_dir = function(bufnr, on_dir)
                    local fname = vim.api.nvim_buf_get_name(bufnr)
                    local markers = require('lspconfig.util').insert_package_json({
                        'tailwind.config.js',
                        'tailwind.config.cjs',
                        'tailwind.config.mjs',
                        'tailwind.config.ts',
                        'postcss.config.js',
                        'postcss.config.cjs',
                        'postcss.config.mjs',
                        'postcss.config.ts',
                    }, 'tailwindcss', fname)
                    local found = vim.fs.find(markers, { path = fname, upward = true })[1]
                    if found then
                        on_dir(vim.fs.dirname(found))
                    end
                end,
            },
            clangd = {},
            pyright = {},
            lua_ls = {
                settings = {
                    Lua = {
                        diagnostics = {
                            globals = { 'vim' },
                        },
                    },
                },
            },
            -- diagnostics in projects with a biome config; formatting is conform's job
            biome = {},
            -- real TS language server: gd/gr/gI/K/references on JS/TS symbols
            -- (biome/eslint are diagnostics+format only, they don't provide navigation)
            vtsls = {},
            -- eslint as a proper LSP: attaches only in projects with an eslint config,
            -- fires LspAttach so all the jump keymaps below light up + gives code actions
            eslint = {},
            -- oxlint --lsp: attaches only in projects with an oxlint config (or oxlint in
            -- package.json), prefers node_modules/.bin/oxlint, adds :LspOxlintFixAll.
            -- oxfmt isn't listed on purpose: it formats through conform, not its LSP.
            oxlint = {},
        }

        require('mason').setup({
            ui = {
                icons = {
                    package_installed = '✓',
                    package_pending = '➜',
                    package_uninstalled = '✗',
                },
            },
        })

        -- Formatters conform.lua runs. Mason installs any that are missing,
        -- so format-on-save works on a fresh machine.
        local formatters = { 'prettier', 'stylua', 'taplo', 'htmlbeautifier', 'oxfmt' }
        local registry = require('mason-registry')
        registry.refresh(function()
            for _, name in ipairs(formatters) do
                local ok, pkg = pcall(registry.get_package, name)
                if ok and not pkg:is_installed() then
                    pkg:install()
                end
            end
        end)

        -- cmp capabilities for every server
        vim.lsp.config('*', {
            capabilities = require('cmp_nvim_lsp').default_capabilities(),
        })
        for name, config in pairs(servers) do
            if next(config) then
                vim.lsp.config(name, config)
            end
        end

        -- lspconfig's oxlint root_dir calls on_dir(nil) when it finds no oxlint
        -- config, and Neovim then starts it rootless in every JS/TS buffer. Keep
        -- its marker detection (config files, package.json, vite+), but only
        -- start the server when a root was found.
        local upstream_oxlint_root = vim.lsp.config.oxlint.root_dir
        vim.lsp.config('oxlint', {
            root_dir = function(bufnr, on_dir)
                upstream_oxlint_root(bufnr, function(root)
                    if root then
                        on_dir(root)
                    end
                end)
            end,
        })

        -- Installs the servers and calls vim.lsp.enable() on them. The enable
        -- list is explicit: by default mason-lspconfig enables every installed
        -- Mason package with a server config, which would also start stylua
        -- (and later oxfmt) as language servers next to conform.
        local enabled = vim.tbl_filter(function(name)
            return name ~= 'rust_analyzer'
        end, vim.tbl_keys(servers))
        require('mason-lspconfig').setup({
            ensure_installed = vim.tbl_keys(servers),
            automatic_enable = enabled,
        })

        -- this attaches keymaps to lsp client
        autocmd('LspAttach', {
            group = lsp_group,
            callback = function(ev)
                local opts = { buffer = ev.buf }

                -- let biome / conform+prettier own formatting; vtsls & eslint
                -- should not compete as LSP format providers on the same buffer
                local client = vim.lsp.get_client_by_id(ev.data.client_id)
                if client and (client.name == 'vtsls' or client.name == 'eslint') then
                    client.server_capabilities.documentFormattingProvider = false
                    client.server_capabilities.documentRangeFormattingProvider = false
                end
                vim.keymap.set('n', '<leader>rn', function()
                    vim.lsp.buf.rename()
                end, opts)
                vim.keymap.set('n', 'gd', function()
                    vim.lsp.buf.definition()
                end, opts)
                vim.keymap.set('n', 'gr', function()
                    vim.lsp.buf.references()
                end, opts)
                vim.keymap.set('n', 'gI', function()
                    vim.lsp.buf.implementation()
                end, opts)
                vim.keymap.set('n', '<leader>D', function()
                    vim.lsp.buf.type_definition()
                end, opts)
                vim.keymap.set('n', 'K', function()
                    vim.lsp.buf.hover()
                end, opts)

                -- [[ Diagnostic keymaps ]]
                -- jump to the previous/next diagnostic and show it in a float
                local function jump(count)
                    vim.diagnostic.jump({
                        count = count,
                        on_jump = function(_, bufnr)
                            vim.diagnostic.open_float({ bufnr = bufnr, scope = 'cursor', focus = false })
                        end,
                    })
                end
                vim.keymap.set('n', '<C-p>', function()
                    jump(-1)
                end, opts)
                vim.keymap.set('n', '<C-n>', function()
                    jump(1)
                end, opts)
                vim.keymap.set('n', '<leader>e', function()
                    vim.diagnostic.open_float()
                end, opts)
                vim.keymap.set('n', '<leader>q', function()
                    vim.diagnostic.setloclist()
                end, opts)

                --[[ Misc ]]
                -- Neovim 0.12's built-in :lsp replaces lspconfig's :LspRestart
                vim.keymap.set('n', '<leader>rs', '<cmd>lsp restart<cr>', opts)
            end,
        })
    end,
}
