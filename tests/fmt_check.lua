-- Headless conform probe. Records which formatters conform would run for the
-- current buffer, formats it, and whether the text changed. Run by tests/run.sh:
--   nvim --headless FILE -c "lua FMT_OUT='path'" -c "luafile tests/fmt_check.lua"
vim.defer_fn(function()
    local conform = require('conform')
    local buf = vim.api.nvim_get_current_buf()
    local names = {}
    for _, f in ipairs(conform.list_formatters_to_run(buf)) do
        table.insert(names, f.name)
    end
    local function text()
        return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), '\n')
    end
    local before = text()
    local result
    conform.format({ bufnr = buf, async = false, timeout_ms = 5000, quiet = true, lsp_format = 'fallback' }, function(err)
        result = err or 'ok'
    end)
    vim.wait(6000, function()
        return result ~= nil
    end)
    vim.fn.writefile({
        string.format(
            'formatters=[%s] result=%s changed=%s',
            table.concat(names, ','),
            tostring(result):gsub('\n', ' '),
            tostring(before ~= text())
        ),
    }, FMT_OUT)
    vim.cmd('qa!')
end, 2500)
