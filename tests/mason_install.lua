-- Installs every Mason package the config asks for, then waits. Run by tests/run.sh.
-- mason-lspconfig skips `ensure_installed` in headless Neovim, and it only enables
-- servers Mason has installed, so without this a new server never attaches in tests.
local registry = require('mason-registry')
local mappings = require('mason-lspconfig').get_mappings().lspconfig_to_package
local wanted = {}
for _, server in ipairs(require('mason-lspconfig.settings').current.ensure_installed) do
    table.insert(wanted, mappings[server] or server)
end
-- formatters lsp.lua installs itself (it isn't gated on headless)
vim.list_extend(wanted, { 'prettier', 'stylua', 'taplo', 'htmlbeautifier', 'oxfmt' })

local pending = {}
registry.refresh(function()
    for _, name in ipairs(wanted) do
        local ok, pkg = pcall(registry.get_package, name)
        if ok and not pkg:is_installed() then
            pending[name] = true
            if not pkg:is_installing() then
                pkg:install()
            end
        end
    end
    pending.__ready = true
end)

local done = vim.wait(300000, function()
    if not pending.__ready then
        return false
    end
    for name in pairs(pending) do
        if name ~= '__ready' then
            -- is_installed() can turn true before the install finishes, so check both
            local pkg = registry.get_package(name)
            if pkg:is_installing() or not pkg:is_installed() then
                return false
            end
        end
    end
    return true
end, 500)

local installed = {}
for name in pairs(pending) do
    if name ~= '__ready' then
        table.insert(installed, name)
    end
end
io.stdout:write(('mason: %s%s\n'):format(
    #installed > 0 and ('installed ' .. table.concat(installed, ', ')) or 'all packages present',
    done and '' or ' (TIMED OUT)'
))
vim.cmd('qa!')
