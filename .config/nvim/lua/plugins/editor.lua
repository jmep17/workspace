return {
  -- Surround: gsa (add), gsd (delete), gsr (replace) — LazyVim mappings
  {
    "echasnovski/mini.surround",
    event = "VeryLazy",
    opts = {
      mappings = {
        add = "gsa",
        delete = "gsd",
        find = "gsf",
        find_left = "gsF",
        highlight = "gsh",
        replace = "gsr",
        update_n_lines = "gsn",
      },
    },
  },

  -- Auto-close brackets/quotes
  {
    "echasnovski/mini.pairs",
    event = "InsertEnter",
    opts = {},
  },

  -- Project-wide find & replace in a buffer you can edit and re-run.
  -- The gap it fills: `:%s` is one file, and the grep picker finds matches
  -- but won't change them — a rename that spans a component, its stories,
  -- and its tests needs both halves in one place. Backed by ripgrep, with a
  -- live preview of every replacement before anything is written.
  {
    "MagicDuck/grug-far.nvim",
    cmd = "GrugFar",
    keys = {
      {
        "<leader>sR",
        function()
          -- transient: the buffer is closed on exit rather than kept around
          require("grug-far").open({ transient = true })
        end,
        mode = { "n", "v" },
        desc = "Search and replace (project)",
      },
    },
    opts = { headerMaxWidth = 80 },
  },

  -- Jump anywhere with s/S
  {
    -- moved from github ggandor/leap.nvim (notice in that repo's README)
    url = "https://codeberg.org/andyg/leap.nvim",
    name = "leap.nvim",
    event = "VeryLazy",
    dependencies = { "tpope/vim-repeat" },
    config = function()
      -- explicit s/S only — create_default_mappings() also claims gs,
      -- which collides with the mini.surround gs* prefix and oil's gs
      vim.keymap.set({ "n", "x", "o" }, "s", "<Plug>(leap-forward)", { desc = "Leap forward" })
      vim.keymap.set({ "n", "x", "o" }, "S", "<Plug>(leap-backward)", { desc = "Leap backward" })
    end,
  },
}
