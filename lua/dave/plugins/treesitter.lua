return {
    {
        'nvim-treesitter/nvim-treesitter',
        branch = 'main',
        lazy = false,
        build = ':TSUpdate',
        config = function()
            require('nvim-treesitter').setup()

            local ensure_installed = {
                'c',
                'cpp',
                'lua',
                'python',
                'rust',
                'javascript',
                'typescript',
                'tsx',
                'json',
                'vim',
                'vimdoc',
                'jsdoc',
            }

            -- Install listed parsers (no-op if already installed; async).
            require('nvim-treesitter').install(ensure_installed)

            -- Enable highlighting (and auto-install missing parsers) per filetype.
            vim.api.nvim_create_autocmd('FileType', {
                callback = function(args)
                    local ft = args.match
                    local lang = vim.treesitter.language.get_lang(ft)
                    if not lang then
                        return
                    end
                    -- Parser already available -> start immediately.
                    local ok, added = pcall(vim.treesitter.language.add, lang)
                    if ok and added then
                        vim.treesitter.start(args.buf, lang)
                        return
                    end
                    -- Otherwise install then start (auto_install behaviour).
                    if vim.tbl_contains(require('nvim-treesitter').get_available(), lang) then
                        require('nvim-treesitter').install(lang):await(function()
                            if vim.api.nvim_buf_is_valid(args.buf) then
                                vim.treesitter.start(args.buf, lang)
                            end
                        end)
                    end
                end,
            })
        end,
    },
    {
        'nvim-treesitter/nvim-treesitter-textobjects',
        branch = 'main',
        dependencies = { 'nvim-treesitter/nvim-treesitter' },
        config = function()
            require('nvim-treesitter-textobjects').setup({
                select = {
                    lookahead = true,
                },
                move = {
                    set_jumps = false,
                },
            })

            local select = require('nvim-treesitter-textobjects.select')
            local move = require('nvim-treesitter-textobjects.move')

            -- select
            local selections = {
                ['af'] = '@function.outer',
                ['if'] = '@function.inner',
                ['ac'] = '@class.outer',
                ['ic'] = '@class.inner',
                ['aa'] = '@parameter.outer',
                ['ia'] = '@parameter.inner',
            }
            for lhs, query in pairs(selections) do
                vim.keymap.set({ 'x', 'o' }, lhs, function()
                    select.select_textobject(query, 'textobjects')
                end, { desc = 'Select ' .. query })
            end

            -- move
            vim.keymap.set({ 'n', 'x', 'o' }, ')', function()
                move.goto_next_start('@function.outer', 'textobjects')
            end, { desc = 'Next function start' })
            vim.keymap.set({ 'n', 'x', 'o' }, '}', function()
                move.goto_next_start('@class.outer', 'textobjects')
            end, { desc = 'Next class start' })
            vim.keymap.set({ 'n', 'x', 'o' }, '(', function()
                move.goto_previous_start('@function.outer', 'textobjects')
            end, { desc = 'Previous function start' })
            vim.keymap.set({ 'n', 'x', 'o' }, '{', function()
                move.goto_previous_start('@class.outer', 'textobjects')
            end, { desc = 'Previous class start' })
            vim.keymap.set({ 'n', 'x', 'o' }, 'ga', function()
                move.goto_next_end('@parameter.outer', 'textobjects')
            end, { desc = 'Next parameter end' })
            vim.keymap.set({ 'n', 'x', 'o' }, 'gA', function()
                move.goto_previous_start('@parameter.outer', 'textobjects')
            end, { desc = 'Previous parameter start' })
        end,
    },
}
