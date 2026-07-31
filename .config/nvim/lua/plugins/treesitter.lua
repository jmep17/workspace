-- nvim-treesitter `main` branch (the maintained rewrite; `master` is frozen).
-- The main branch is install-only: highlighting/indent are enabled per-buffer
-- via core APIs in the FileType autocmd below.
return {
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    build = ":TSUpdate",
    lazy = false,
    config = function()
      local parsers = {
        "bash",
        "css",
        "diff",
        "dockerfile",
        "fish",
        "gitcommit",
        "gitignore",
        "graphql",
        "html",
        "http", -- .http request files (kulala — see http.lua)
        "javascript",
        "jsdoc",
        "json", -- also parses jsonc; there is no separate jsonc parser
        "lua", -- lua/luadoc/query/vim/vimdoc: for editing this config
        "luadoc",
        "markdown",
        "markdown_inline",
        "python",
        "query",
        "regex",
        "scss",
        "toml",
        "tsx",
        "typescript",
        "vim",
        "vimdoc",
        "yaml",
      }
      require("nvim-treesitter").install(parsers)

      vim.api.nvim_create_autocmd("FileType", {
        group = vim.api.nvim_create_augroup("wsnvim_treesitter", { clear = true }),
        callback = function(event)
          local ok = pcall(vim.treesitter.start, event.buf)
          if ok then
            vim.bo[event.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
          end
        end,
      })
    end,
  },

  -- Auto-close/rename JSX and HTML tags
  {
    "windwp/nvim-ts-autotag",
    event = { "BufReadPre", "BufNewFile" },
    opts = {},
  },

  -- Sticky header showing the enclosing scope that has scrolled off the top.
  -- Worth it in JSX specifically: nesting is deep and the tags are far apart,
  -- so "which component/handler am I inside" is a real question by the time
  -- you're 60 lines into a render.
  {
    "nvim-treesitter/nvim-treesitter-context",
    event = { "BufReadPost", "BufNewFile" },
    keys = {
      { "<leader>uk", "<cmd>TSContext toggle<cr>", desc = "Toggle treesitter context" },
    },
    opts = {
      max_lines = 3, -- a header, not a second window
      multiline_threshold = 1, -- collapse multi-line signatures to one line
      trim_scope = "outer",
    },
  },

  -- Correct commentstring inside JSX/TSX for native `gc` commenting
  {
    "JoosepAlviste/nvim-ts-context-commentstring",
    event = { "BufReadPre", "BufNewFile" },
    config = function()
      require("ts_context_commentstring").setup({ enable_autocmd = false })
      local get_option = vim.filetype.get_option
      ---@diagnostic disable-next-line: duplicate-set-field
      vim.filetype.get_option = function(filetype, option)
        return option == "commentstring"
            and require("ts_context_commentstring.internal").calculate_commentstring()
          or get_option(filetype, option)
      end
    end,
  },
}
