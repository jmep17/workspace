-- render-markdown.nvim: renders markdown in the buffer it's edited in —
-- headings as filled bars, tables aligned, code blocks with a language
-- badge, checkboxes as real boxes — instead of leaving it as raw `##` noise
-- or forcing a browser preview.
--
-- Earns its place beyond READMEs: this repo's specs, ADRs, and CLAUDE.md are
-- all markdown, and Claude's answers land in markdown buffers too.
--
-- It drives `conceallevel` itself, per window, and restores it on exit —
-- nothing to set in options.lua. Text under the cursor line un-conceals
-- (anti_conceal, on by default) so editing never fights the rendering.
return {
  "MeanderingProgrammer/render-markdown.nvim",
  dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-tree/nvim-web-devicons" },
  ft = { "markdown" },
  keys = {
    { "<leader>um", "<cmd>RenderMarkdown buf_toggle<cr>", desc = "Toggle markdown rendering" },
  },
  opts = {
    heading = {
      -- Width-of-the-text bars rather than full-width ones: on a wide
      -- terminal a full-width heading block is a wall of colour.
      width = "block",
      min_width = 40,
      icons = { "󰲡 ", "󰲣 ", "󰲥 ", "󰲧 ", "󰲩 ", "󰲫 " },
    },
    code = {
      width = "block",
      min_width = 60,
      language_name = true,
      border = "thick",
    },
    bullet = { icons = { "●", "○", "◆", "◇" } },
    checkbox = {
      unchecked = { icon = "󰄱 " },
      checked = { icon = "󰱒 " },
    },
  },
}
