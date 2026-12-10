local conform = require("conform")

local clang_format = { "clang-format" }

conform.setup({
    -- Compound filetypes such as "cpp.doxygen" also match their base filetype.
    formatters_by_ft = {
        c = clang_format,
        cpp = clang_format,
        objc = clang_format,
        objcpp = clang_format,
        cuda = clang_format,
        glsl = clang_format,
        metal = clang_format,
        rust = { "rustfmt" },
    },
    formatters = {
        -- Only format projects that provide a .clang-format.
        ["clang-format"] = { prepend_args = { "--style=file", "--fallback-style=none" } },
        -- Cargo.toml's edition wins; this applies to standalone .rs files.
        rustfmt = { options = { default_edition = "2024" } },
    },
    -- Failures are reported with vim.notify and never block the write.
    format_on_save = function(bufnr)
        if vim.g.disable_autoformat or vim.b[bufnr].disable_autoformat then
            return
        end
        return { timeout_ms = 1000, lsp_format = "never" }
    end,
})

vim.api.nvim_create_user_command("FormatDisable", function(args)
    if args.bang then
        vim.b.disable_autoformat = true
    else
        vim.g.disable_autoformat = true
    end
end, { desc = "Disable format-on-save (! for this buffer only)", bang = true })

vim.api.nvim_create_user_command("FormatEnable", function()
    vim.b.disable_autoformat = false
    vim.g.disable_autoformat = false
end, { desc = "Re-enable format-on-save" })
