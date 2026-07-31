-- package-info.nvim: annotates package.json with what each dependency's
-- latest published version actually is, so an out-of-date range is visible
-- where you read it instead of after an `npm outdated` round trip.
--
-- Loads only when a package.json is opened, and its keymaps are buffer-local
-- for the same reason — `<leader>p…` means nothing in a .tsx buffer, so it
-- doesn't get to occupy that prefix globally (same pattern as the LspAttach
-- maps in lsp.lua).
--
-- Reads the lockfile to pick the package manager (npm/yarn/pnpm/bun), so no
-- configuration is needed per project. Requires that manager on PATH.
return {
  "vuki656/package-info.nvim",
  dependencies = { "MunifTanjim/nui.nvim" },
  event = "BufRead package.json",
  opts = {
    autostart = true,
    hide_up_to_date = true, -- only annotate what's actually behind
    hide_unstable_versions = true, -- no alpha/beta/rc as an "update"
    icons = {
      enable = true,
      style = { up_to_date = "|  ", outdated = "|  ", invalid = "|  " },
    },
  },
  config = function(_, opts)
    require("package-info").setup(opts)

    vim.api.nvim_create_autocmd({ "BufRead", "BufNewFile" }, {
      group = vim.api.nvim_create_augroup("wsnvim_package_info", { clear = true }),
      pattern = "package.json",
      callback = function(event)
        -- stylua: ignore start
        local map = function(lhs, rhs, desc)
          vim.keymap.set("n", lhs, rhs, { buffer = event.buf, silent = true, desc = desc })
        end
        map("<leader>pt", "<cmd>PackageInfoToggle<cr>", "Toggle version annotations")
        map("<leader>pu", "<cmd>PackageInfoUpdate<cr>", "Update package on line")
        map("<leader>pi", "<cmd>PackageInfoInstall<cr>", "Install a new package")
        map("<leader>pd", "<cmd>PackageInfoDelete<cr>", "Delete package on line")
        map("<leader>pc", "<cmd>PackageInfoChangeVersion<cr>", "Change package version")
        -- stylua: ignore end
        require("which-key").add({ "<leader>p", group = "package.json", buffer = event.buf })
      end,
    })
  end,
}
