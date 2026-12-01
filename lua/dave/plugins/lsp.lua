return {
    'neovim/nvim-lspconfig',
    version = '1.8.0',
    dependencies = {
        'williamboman/mason.nvim',
        { 'williamboman/mason-lspconfig.nvim', version = '1.32.0' },
    },

    config = function()
        local augroup = vim.api.nvim_create_augroup
        local autocmd = vim.api.nvim_create_autocmd
        local lsp_group = augroup('lsp', {})

        local servers = {
            rust_analyzer = {},
            tailwindcss = {},
            clangd = {},
            pyright = {},
            lua_ls = {
                Lua = {
                    diagnostics = {
                        globals = { 'vim' },
                    },
                },
            },
            biome = {
                cmd = { 'biome', 'lsp-proxy' },
                filetypes = {
                    'astro',
                    'css',
                    'graphql',
                    'javascript',
                    'javascriptreact',
                    'json',
                    'jsonc',
                    'svelte',
                    'typescript',
                    'typescript.tsx',
                    'typescriptreact',
                    'vue',
                },
            },
            -- real TS language server: gd/gr/gI/K/references on JS/TS symbols
            -- (biome/eslint are diagnostics+format only, they don't provide navigation)
            vtsls = {},
            -- eslint as a proper LSP: attaches only in projects with an eslint config,
            -- fires LspAttach so all the jump keymaps below light up + gives code actions
            eslint = {},
        }

        local mason = require('mason')
        local mason_lspconfig = require('mason-lspconfig')

        mason.setup({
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
        local formatters = { 'prettier', 'stylua', 'taplo', 'htmlbeautifier' }
        local registry = require('mason-registry')
        registry.refresh(function()
            for _, name in ipairs(formatters) do
                local ok, pkg = pcall(registry.get_package, name)
                if ok and not pkg:is_installed() then
                    pkg:install()
                end
            end
        end)
        mason_lspconfig.setup({
            ensure_installed = vim.tbl_keys(servers),
            automatic_installation = true,
            handlers = {
                function(serverName)
                    if serverName == 'rust_analyzer' then
                        return
                    end
                    require('lspconfig')[serverName].setup({
                        capabilities = require('cmp_nvim_lsp').default_capabilities(
                            vim.lsp.protocol.make_client_capabilities()
                        ),
                        -- on_attach = attach, -- attach not needed as augroup is made in init.lua for global snippets
                        settings = servers[serverName],
                        filetypes = (servers[serverName] or {}).filetypes,
                    })
                end,
            },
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
                vim.keymap.set('n', '<C-p>', function()
                    vim.diagnostic.goto_prev()
                end, opts)
                vim.keymap.set('n', '<C-n>', function()
                    vim.diagnostic.goto_next()
                end, opts)
                vim.keymap.set('n', '<leader>e', function()
                    vim.diagnostic.open_float()
                end, opts)
                vim.keymap.set('n', '<leader>q', function()
                    vim.diagnostic.setloclist()
                end, opts)

                --[[ Misc ]]
                vim.keymap.set('n', '<leader>rs', ':LspRestart<cr>', opts)
            end,
        })
    end,
}
