return {
  -- Statusline
  {
    "nvim-lualine/lualine.nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    event = "VeryLazy",
    opts = function()
      -- Reuse the diagnostic signs from lsp.lua rather than a second set of
      -- glyphs: the statusline count and the sign column stay in agreement.
      local signs = vim.diagnostic.config().signs
      local icons = type(signs) == "table" and signs.text or {}

      return {
        options = {
          theme = "auto", -- follows whatever <leader>uC lands on
          globalstatus = true,
          -- Powerline separators — these are Nerd Font glyphs, which the
          -- terminal font already has to supply for the icons anyway.
          section_separators = { left = "", right = "" },
          component_separators = { left = "", right = "" },
          disabled_filetypes = { statusline = { "snacks_dashboard" } },
        },
        sections = {
          lualine_a = { "mode" },
          lualine_b = { "branch" },
          lualine_c = {
            {
              "diagnostics",
              symbols = {
                error = (icons[vim.diagnostic.severity.ERROR] or "E") .. " ",
                warn = (icons[vim.diagnostic.severity.WARN] or "W") .. " ",
                hint = (icons[vim.diagnostic.severity.HINT] or "H") .. " ",
                info = (icons[vim.diagnostic.severity.INFO] or "I") .. " ",
              },
            },
            { "filetype", icon_only = true, separator = "", padding = { left = 1, right = 0 } },
            { "filename", path = 1, symbols = { modified = "  ", readonly = " ", unnamed = "" } },
          },
          lualine_x = {
            {
              -- Macro recording is otherwise only visible in the message
              -- area, which noice's cmdline popup takes over.
              function()
                local reg = vim.fn.reg_recording()
                return reg ~= "" and ("󰑊 @" .. reg) or ""
              end,
              color = "DiagnosticWarn",
            },
            {
              require("lazy.status").updates,
              cond = require("lazy.status").has_updates,
              color = "Comment",
            },
            {
              -- attached LSP clients
              function()
                local clients = vim.lsp.get_clients({ bufnr = 0 })
                if #clients == 0 then
                  return ""
                end
                local names = {}
                for _, client in ipairs(clients) do
                  names[#names + 1] = client.name
                end
                return "  " .. table.concat(names, " ")
              end,
              color = "Comment",
            },
            { "diff", symbols = { added = " ", modified = " ", removed = " " } },
          },
          lualine_y = { "progress" },
          lualine_z = { "location" },
        },
        extensions = { "lazy", "mason", "nvim-dap-ui", "quickfix", "trouble" },
      }
    end,
  },

  -- Keymap discoverability
  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    keys = {
      {
        "<leader>?",
        function()
          require("which-key").show({ global = false })
        end,
        desc = "Buffer-local keymaps (which-key)",
      },
    },
    opts = {
      -- helix preset: a bottom-anchored panel instead of the centred popup.
      -- It doesn't cover the code you're looking at while deciding.
      preset = "helix",
      spec = {
        { "<leader>a", group = "ai (claude)" },
        { "<leader>b", group = "buffer" },
        { "<leader>c", group = "code" },
        { "<leader>d", group = "debug" },
        { "<leader>f", group = "find" },
        { "<leader>g", group = "git" },
        { "<leader>gh", group = "hunks" },
        { "<leader>gp", group = "pull requests (octo)" },
        { "<leader>R", group = "rest (kulala)" },
        { "<leader>s", group = "search" },
        { "<leader>sn", group = "noice" },
        { "<leader>t", group = "test" },
        { "<leader>u", group = "ui/toggles" },
        { "<leader>x", group = "lists" },
      },
    },
  },
}
