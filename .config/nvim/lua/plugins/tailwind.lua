-- tailwind-tools.nvim: the Tailwind-specific half of frontend colour work.
--
-- Division of labour with nvim-highlight-colors (css.lua): this plugin owns
-- *class names*, that one owns *colour literals* (hex/rgb/hsl/var()). They
-- overlap on Tailwind classes, so `enable_tailwind` is off over there — and
-- this side wins the overlap because it asks tailwindcss-language-server for
-- the colour, which means a class resolves through the project's own
-- tailwind.config theme. The other plugin matches class names against a
-- built-in table of stock Tailwind colours, so a customised palette (any
-- real project) renders the wrong swatch.
--
-- Requires the tailwindcss server, which lsp.lua already enables. That file
-- stays the single owner of server config, hence `server.override = false`:
-- with the default `true` this plugin registers tailwindcss a second time.
--
-- `TailwindSort` (class sorting, via the official Prettier plugin's
-- algorithm) is a remote plugin — it needs the node host, `npm i -g neovim`,
-- and `:UpdateRemotePlugins`. Colours and conceal are pure Lua and work
-- without it.
return {
  "luckasRanarison/tailwind-tools.nvim",
  name = "tailwind-tools",
  build = ":UpdateRemotePlugins",
  dependencies = { "nvim-treesitter/nvim-treesitter" },
  ft = { "html", "css", "scss", "javascriptreact", "typescriptreact", "svelte", "vue", "astro" },
  cmd = { "TailwindConcealToggle", "TailwindColorToggle", "TailwindSort", "TailwindSortSelection" },
  -- stylua: ignore
  keys = {
    { "<leader>uT", "<cmd>TailwindConcealToggle<cr>", desc = "Toggle Tailwind class conceal" },
    { "<leader>ut", "<cmd>TailwindColorToggle<cr>", desc = "Toggle Tailwind colour hints" },
    { "<leader>cs", "<cmd>TailwindSort<cr>", desc = "Sort Tailwind classes" },
    { "<leader>cs", "<cmd>TailwindSortSelection<cr>", mode = "v", desc = "Sort Tailwind classes (selection)" },
  },
  opts = {
    server = { override = false },
    document_color = {
      enabled = true,
      kind = "inline",
      inline_symbol = "󰝤 ",
      debounce = 200,
    },
    conceal = {
      -- Collapses a class attribute to a single symbol so a 200-character
      -- utility string stops burying the markup. Only long ones — under
      -- min_length the classes are still readable and hiding them costs
      -- more than it saves. <leader>uT toggles, and the real text is always
      -- revealed on the cursor line.
      enabled = true,
      min_length = 30,
      symbol = "󱏿",
    },
  },
}
