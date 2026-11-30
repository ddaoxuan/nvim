return {
    'folke/snacks.nvim',
    priority = 1000,
    lazy = false,
    init = function()
        -- Rex speaks the Kitty graphics protocol (incl. unicode placeholders),
        -- but snacks doesn't know it by name. Tell snacks to treat it as Kitty.
        if vim.env.TERM_PROGRAM == 'rex' then
            vim.env.SNACKS_KITTY = '1'
        end
    end,
    ---@type snacks.Config
    opts = {
        -- Only the image module: inline images, mermaid diagrams and math in markdown.
        image = { enabled = true },
    },
}
