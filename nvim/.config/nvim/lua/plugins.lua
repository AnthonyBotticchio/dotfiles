return {
    {
        "mason-org/mason-lspconfig.nvim",
        opts = {
            ensure_installed = {
                "neocmake",
                "glsl_analyzer",
                "rust_analyzer"
            },
        },
        dependencies = {
            {
                "mason-org/mason.nvim",
                opts = {
                    PATH = "append",
                },
            },
            "neovim/nvim-lspconfig",
        },
    },
    -- Format on save; configured in lua/formatting.lua.
    { "stevearc/conform.nvim" },
    {
        "nvim-treesitter/nvim-treesitter",
        build = ":TSUpdate",
        config = function()
            local ts = require("nvim-treesitter")
            local parsers = { "c", "cpp", "cmake", "lua" }
            ts.install(parsers)

            -- Metal keeps its own LSP filetype and uses the C++ grammar for highlighting.
            vim.treesitter.language.register("cpp", "metal")

            vim.api.nvim_create_autocmd("FileType", {
                group = vim.api.nvim_create_augroup("UserTreesitter", { clear = true }),
                pattern = { "c", "cpp", "cmake", "lua", "metal" },
                callback = function(event)
                    vim.treesitter.start(event.buf)
                    vim.bo[event.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
                end,
            })
        end,
    },
    {
        "folke/tokyonight.nvim",
        priority = 1000,
        config = function()
            vim.cmd.colorscheme("tokyonight")
            vim.api.nvim_set_hl(0, "Normal", { bg = "none" })
            vim.api.nvim_set_hl(0, "NormalNC", { bg = "none" })
            vim.api.nvim_set_hl(0, "NonText", { bg = "none" })
        end,
    },
    {
        "akinsho/bufferline.nvim",
        version = "*",
        dependencies = { "nvim-tree/nvim-web-devicons" },
        opts = {},
    },
    {
        "nvim-telescope/telescope.nvim",
        version = "*",
        dependencies = {
            "nvim-lua/plenary.nvim",
            {
                "nvim-telescope/telescope-fzf-native.nvim",
                build = vim.fn.has("win32") == 1
                    and "cmake -S. -Bbuild -DCMAKE_BUILD_TYPE=Release && cmake --build build --config Release && cmake --install build --prefix build"
                    or "make",
            },
        },
        config = function()
            local telescope = require("telescope")
            telescope.setup({})
            telescope.load_extension("fzf")
        end,
    },
}
