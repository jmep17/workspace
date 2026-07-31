-- Inline colour swatches (see ADR 0007).
--
-- Renders a coloured block next to anything that denotes a colour: hex, rgb(),
-- hsl(), named colours, Tailwind class names, and — the reason this is here —
-- `var(--token)` usages, which are resolved to the value the variable is
-- declared with. That resolution is buffer-local: a `var(--x)` whose `--x`
-- lives in another file (a shared tokens.css) gets no swatch, because the
-- plugin only scans the current buffer. `gd`/`K` on the variable covers that
-- case instead — css_variables answers those cross-file (see lsp.lua).
--
-- `virtual` render keeps the source text its normal colour and puts the swatch
-- in front of the value, rather than repainting the text itself.
return {
  "brenoprata10/nvim-highlight-colors",
  event = { "BufReadPre", "BufNewFile" },
  cmd = "HighlightColors",
  keys = {
    {
      "<leader>uc",
      function()
        require("nvim-highlight-colors").toggle()
      end,
      desc = "Toggle colour swatches",
    },
  },
  opts = {
    render = "virtual",
    virtual_symbol = "󱓻",
    virtual_symbol_position = "inline",
    virtual_symbol_prefix = "",
    virtual_symbol_suffix = " ",
    enable_var_usage = true,
    -- Off deliberately: tailwind-tools.nvim renders class colours from the
    -- language server, so they follow the project's tailwind.config theme.
    -- This plugin's Tailwind support is a static table of stock colours,
    -- which renders a confidently wrong swatch on any customised palette.
    enable_tailwind = false,
    exclude_filetypes = {
      "help",
      "lazy",
      "mason",
      "noice",
      "snacks_picker_list",
      "snacks_picker_input",
    },
    exclude_buftypes = { "nofile", "prompt", "terminal" },
    -- Colour scanning is regex over the visible range, but variable lookup
    -- walks the whole buffer — skip files big enough for that to be felt.
    exclude_buffer = function(bufnr)
      local name = vim.api.nvim_buf_get_name(bufnr)
      local ok, stats = pcall(vim.uv.fs_stat, name)
      return ok and stats and stats.size > 512 * 1024
    end,
  },
}
