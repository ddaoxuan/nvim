return {
    'MeanderingProgrammer/render-markdown.nvim',
    ft = { 'markdown' },
    dependencies = { 'nvim-treesitter/nvim-treesitter', 'nvim-tree/nvim-web-devicons' },
    opts = {
        -- 'hide' (the default) conceals the closing ``` line, which also hides
        -- the mermaid chart snacks.image attaches below it.
        code = { border = 'thin' },
    },
    keys = {
        { '<leader>mp', '<cmd>RenderMarkdown toggle<cr>', desc = 'Toggle markdown render' },
    },
}
