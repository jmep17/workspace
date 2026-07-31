-- The `<leader>x` "lists" group: things that collect results across the
-- project and let you walk them.
--
-- trouble.nvim vs the snacks pickers already bound on `<leader>s`: a picker
-- is for *finding one thing* — it's modal, fuzzy, and closes on pick. Trouble
-- is a persistent window you keep open while working through a list, with
-- the whole set visible and grouped by file. Different jobs; the diagnostics
-- picker (`<leader>sd`) stays.
return {
  {
    "folke/trouble.nvim",
    cmd = "Trouble",
    -- stylua: ignore
    keys = {
      { "<leader>xx", "<cmd>Trouble diagnostics toggle<cr>", desc = "Diagnostics (project)" },
      { "<leader>xX", "<cmd>Trouble diagnostics toggle filter.buf=0<cr>", desc = "Diagnostics (buffer)" },
      { "<leader>xs", "<cmd>Trouble symbols toggle<cr>", desc = "Symbols outline" },
      { "<leader>xr", "<cmd>Trouble lsp toggle<cr>", desc = "LSP references/definitions" },
      { "<leader>xL", "<cmd>Trouble loclist toggle<cr>", desc = "Location list" },
      { "<leader>xQ", "<cmd>Trouble qflist toggle<cr>", desc = "Quickfix list" },
    },
    opts = {
      focus = true, -- jump into the list on open; it's a working surface
    },
  },

  {
    -- Highlights TODO/FIXME/HACK/NOTE/WARN/PERF/TEST in comments and makes
    -- them navigable. The payoff is the project-wide list: the TODOs you
    -- left behind stop depending on remembering to grep for them.
    "folke/todo-comments.nvim",
    dependencies = { "nvim-lua/plenary.nvim" },
    event = { "BufReadPost", "BufNewFile" },
    cmd = { "TodoTrouble", "TodoQuickFix" },
    -- stylua: ignore
    keys = {
      { "]t", function() require("todo-comments").jump_next() end, desc = "Next todo comment" },
      { "[t", function() require("todo-comments").jump_prev() end, desc = "Prev todo comment" },
      { "<leader>xt", "<cmd>Trouble todo toggle<cr>", desc = "Todo list" },
      { "<leader>st", function() Snacks.picker.todo_comments() end, desc = "Todo comments" },
    },
    opts = {},
  },
}
