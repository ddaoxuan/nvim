-- Headless LSP probe. Waits for clients, then asks for definition and hover
-- at a position and records diagnostics. Run by tests/run.sh:
--   nvim --headless FILE -c "lua LSP_CHECK={line=L,col=C,out='path'}" -c "luafile tests/lsp_check.lua"
-- line is 1-based, col is 0-based.
local cfg = LSP_CHECK
local out = {}
local function p(s)
    table.insert(out, s)
end
local buf = vim.api.nvim_get_current_buf()

local function finish()
    p('diagnostics=' .. #vim.diagnostic.get(buf))
    for _, d in ipairs(vim.diagnostic.get(buf)) do
        p('diag[' .. (d.source or '?') .. '] line ' .. (d.lnum + 1) .. ': ' .. d.message:gsub('\n', ' '))
    end
    p('errmsg=' .. vim.v.errmsg)
    vim.fn.writefile(out, cfg.out)
    vim.cmd('qa!')
end

-- wait for every expected client (cfg.want), or any client if none are named
local start = vim.uv.hrtime()
local function attached(name)
    return #vim.lsp.get_clients({ bufnr = buf, name = name }) > 0
end
vim.wait(30000, function()
    if not cfg.want or #cfg.want == 0 then
        return #vim.lsp.get_clients({ bufnr = buf }) > 0
    end
    for _, name in ipairs(cfg.want) do
        if not attached(name) then
            return false
        end
    end
    return true
end, 100)
p('attach_ms=' .. math.floor((vim.uv.hrtime() - start) / 1e6))
vim.wait(1000)

local names = {}
for _, c in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
    table.insert(names, c.name)
end
table.sort(names)
p('filetype=' .. vim.bo.filetype)
p('clients=' .. table.concat(names, ','))
if #names == 0 then
    return finish()
end

local params = {
    textDocument = { uri = vim.uri_from_bufnr(buf) },
    position = { line = cfg.line - 1, character = cfg.col },
}

local def
vim.wait(40000, function()
    local res = vim.lsp.buf_request_sync(buf, 'textDocument/definition', params, 5000) or {}
    for id, r in pairs(res) do
        local loc = r.result and (r.result[1] or r.result)
        if loc and (loc.uri or loc.targetUri) then
            local range = loc.range or loc.targetSelectionRange
            def = vim.lsp.get_client_by_id(id).name .. ' -> line ' .. (range.start.line + 1)
            return true
        end
    end
    return false
end, 1000)
p('definition=' .. tostring(def))

local hov
local res = vim.lsp.buf_request_sync(buf, 'textDocument/hover', params, 5000) or {}
for id, r in pairs(res) do
    if r.result and r.result.contents then
        local c = r.result.contents
        local text = type(c) == 'string' and c or c.value or (c[1] and (c[1].value or c[1])) or vim.inspect(c)
        hov = vim.lsp.get_client_by_id(id).name .. ': ' .. tostring(text):gsub('\n', ' '):sub(1, 120)
    end
end
p('hover=' .. tostring(hov))

-- give push-diagnostics servers (eslint, biome, oxlint) time to publish
vim.wait(5000, function()
    return #vim.diagnostic.get(buf) > 0
end, 250)

-- optional: run an Ex command (e.g. a fix-all) and record whether the buffer changed
if cfg.cmd and cfg.cmd ~= '' then
    local before = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), '\n')
    local ok, err = pcall(vim.cmd, cfg.cmd)
    local changed = vim.wait(5000, function()
        return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), '\n') ~= before
    end, 100)
    p('cmd=' .. cfg.cmd .. ' ok=' .. tostring(ok) .. (ok and '' or (' err=' .. tostring(err))))
    p('cmd_changed=' .. tostring(changed))
    if changed then
        for _, l in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
            p('after: ' .. l)
        end
    end
end
finish()
