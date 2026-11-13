vim.diagnostic.config({ virtual_text = true })

vim.filetype.add({
    extension = {
        metal = "metal",
    },
})

-- Mason enables the other servers; clangd uses the system installation.
vim.lsp.config("clangd", {
    filetypes = { "c", "cpp", "objc", "objcpp", "cuda" },
    root_markers = { ".git", "Makefile", "CMakeLists.txt" },
})

vim.lsp.config("cmake", {
    root_markers = {
        "CMakePresets.json", "CTestConfig.cmake", ".git", "build", "cmake",
        "CMakeLists.txt",
    },
})

vim.lsp.config("ansiblels", {
    settings = {
        ansible = {
            validation = {
                lint = {
                    enabled = false,
                },
            },
        },
    },
})

-- Built from the submodule inside the Stow-managed Neovim configuration.
local metal_lsp = vim.fs.joinpath(
    vim.fn.stdpath("config"), "external", "metal-lsp", ".build", "release", "metal-lsp"
)
vim.lsp.config("metal_lsp", {
    cmd = { metal_lsp },
    filetypes = { "metal" },
    root_markers = { ".git", "CMakeLists.txt", "Package.swift" },
})

vim.lsp.enable("clangd")
if vim.fn.has("mac") == 1 and vim.fn.executable(metal_lsp) == 1 then
    vim.lsp.enable("metal_lsp")
end

local function complete(findstart, base)
    local col = vim.api.nvim_win_get_cursor(0)[2]
    local before = vim.api.nvim_get_current_line():sub(1, col)
    if before:match("^%s*$") then
        return findstart == 1 and -3 or {}
    end
    return vim.lsp.omnifunc(findstart, base)
end

-- Suppress automatic suggestions on blank or whitespace-only input.
vim.api.nvim_create_autocmd("LspAttach", {
    group = vim.api.nvim_create_augroup("UserLspCompletion", { clear = true }),
    callback = function(event)
        local client = vim.lsp.get_client_by_id(event.data.client_id)
        if client and client:supports_method("textDocument/completion") then
            vim.lsp.completion.enable(true, client.id, event.buf)
            vim.bo[event.buf].completefunc = "v:lua.require'lsp'.complete"
            vim.bo[event.buf].complete = "F"
            vim.bo[event.buf].autocomplete = true
        end
    end,
})

return { complete = complete }
