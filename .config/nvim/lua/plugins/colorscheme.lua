-- Colourschemes. catppuccin-mocha is the default (see init.lua); the last
-- `:colorscheme` choice persists via lua/config/theme.lua, so switching with
-- <leader>uC sticks across restarts.
--
-- Why catppuccin over the others: it is the only one of these that ships
-- hand-written highlight groups for *every* plugin in this config (blink,
-- snacks, noice, trouble, render-markdown, octo, neotest, dap…). The rest
-- fall back on generic groups, which leaves plugin UI looking approximately
-- right rather than deliberately styled. Integrations below are listed
-- explicitly rather than via `auto_integrations = true` — the plugin set here
-- is known, and an explicit list is greppable when a plugin is added or cut.
--
-- gruvbox stays installed: it was the default until this overhaul, and
-- keeping it means reverting the look is one <leader>uC away.
return {
  {
    "catppuccin/nvim",
    name = "catppuccin",
    lazy = false,
    priority = 1000,
    opts = {
      flavour = "mocha",
      background = { light = "latte", dark = "mocha" },
      term_colors = true, -- :terminal and lazygit inherit the palette
      styles = {
        -- Italics carry meaning here: comments and control flow recede,
        -- everything else stays upright. Needs a font with a real italic
        -- (Maple Mono NF has one — see .config/ghostty/config).
        comments = { "italic" },
        conditionals = { "italic" },
      },
      integrations = {
        blink_cmp = true,
        dap = true,
        dap_ui = true,
        diffview = true,
        gitsigns = true,
        grug_far = true,
        leap = true,
        lsp_trouble = true,
        markdown = true,
        mason = true,
        mini = { enabled = true, indentscope_color = "surface2" },
        native_lsp = { enabled = true, inlay_hints = { background = true } },
        neotest = true,
        noice = true,
        notify = false, -- snacks.notifier renders notifications, not nvim-notify
        octo = true,
        render_markdown = true,
        semantic_tokens = true,
        snacks = true,
        treesitter = true,
        treesitter_context = true,
        which_key = true,
      },
    },
  },

  -- Alternates, all reachable from <leader>uC. Loaded eagerly (not `lazy`)
  -- because the picker previews a scheme by applying it, which needs the
  -- plugin already on the runtimepath.
  { "folke/tokyonight.nvim", lazy = false, priority = 900, opts = { style = "night" } },
  { "rose-pine/neovim", name = "rose-pine", lazy = false, priority = 900, opts = { variant = "moon" } },
  { "rebelot/kanagawa.nvim", lazy = false, priority = 900, opts = {} },
  { "ellisonleao/gruvbox.nvim", lazy = false, priority = 900, opts = {} },
}
