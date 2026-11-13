local clangd_filetypes = { c = true, cpp = true, objc = true, objcpp = true, cuda = true }

vim.api.nvim_create_autocmd("BufWritePre", {
    group = vim.api.nvim_create_augroup("FormatOnSave", { clear = true }),
    callback = function(event)
        local filetype = vim.bo[event.buf].filetype
        if filetype == "glsl" or filetype == "rust" then
            local lines = vim.api.nvim_buf_get_lines(event.buf, 0, -1, false)
            local filename = vim.api.nvim_buf_get_name(event.buf)
            local command = filetype == "rust"
                and { "rustfmt", "--edition", "2024" }
                or { "clang-format", "--style=file", "--assume-filename=" .. filename }
            if vim.fn.executable(command[1]) ~= 1 then
                vim.notify(command[1] .. " is not available on PATH; skipping formatting.", vim.log.levels.WARN)
                return
            end
            local result = vim.system(command, { stdin = table.concat(lines, "\n") .. "\n", text = true, cwd = vim.fs.dirname(filename) }):wait(1000)
            if result.code ~= 0 then
                error(("%s formatting failed (exit %s): %s"):format(filetype, result.code, result.stderr or ""))
            end
            local formatted = vim.split(result.stdout, "\n", { plain = true })
            if formatted[#formatted] == "" then
                table.remove(formatted)
            end
            if not vim.deep_equal(lines, formatted) then
                local view = vim.fn.winsaveview()
                vim.api.nvim_buf_set_lines(event.buf, 0, -1, false, formatted)
                vim.fn.winrestview(view)
            end
        elseif clangd_filetypes[filetype] then
            local clients = vim.lsp.get_clients({
                bufnr = event.buf,
                name = "clangd",
                method = "textDocument/formatting",
            })
            if #clients > 0 then
                vim.lsp.buf.format({ bufnr = event.buf, name = "clangd", timeout_ms = 1000 })
            end
        end
    end,
})
