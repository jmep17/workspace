-- LSP layer: Mason installs servers/tools, nvim-lspconfig provides server
-- definitions, native vim.lsp.config()/enable() (0.11+) wires them up.
--
-- Server choices (each a one-line swap by design):
--   TypeScript: vtsls        (swap candidate: tsgo when it matures)
--   Python:     basedpyright (swap candidate: pyrefly) + ruff for lint/format
return {
  {
    "mason-org/mason.nvim",
    cmd = "Mason",
    build = ":MasonUpdate",
    opts = {},
  },

  {
    "WhoIsSethDaniel/mason-tool-installer.nvim",
    dependencies = { "mason-org/mason.nvim" },
    event = "VeryLazy",
    opts = {
      ensure_installed = {
        -- formatters
        "prettier",
        "stylua",
        -- linters without an LSP (nvim-lint)
        "shellcheck",
        "hadolint",
        "markdownlint",
        -- debuggers
        "debugpy",
        "js-debug-adapter",
      },
    },
  },

  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = {
      "mason-org/mason.nvim",
      { "mason-org/mason-lspconfig.nvim", opts = {} },
    },
    config = function()
      -- Diagnostics UI
      vim.diagnostic.config({
        underline = true,
        update_in_insert = false,
        severity_sort = true,
        virtual_text = { spacing = 2, source = "if_many" },
        float = { border = "rounded", source = "if_many" },
        signs = {
          text = {
            [vim.diagnostic.severity.ERROR] = "✘",
            [vim.diagnostic.severity.WARN] = "▲",
            [vim.diagnostic.severity.HINT] = "⚑",
            [vim.diagnostic.severity.INFO] = "»",
          },
        },
      })

      -- Server settings (overrides merged onto nvim-lspconfig defaults)
      vim.lsp.config("basedpyright", {
        settings = {
          basedpyright = {
            disableOrganizeImports = true, -- ruff owns imports
            analysis = {
              typeCheckingMode = "standard",
            },
          },
        },
      })

      vim.lsp.config("lua_ls", {
        settings = {
          Lua = {
            workspace = { checkThirdParty = false },
            completion = { callSnippet = "Replace" },
          },
        },
      })

      -- CSS modules: resolves `styles.foo` in JS/TS back to `.foo` in the
      -- sibling *.module.css. If the build camelCases kebab-case classnames
      -- (`.btn--lg` consumed as `styles.btnLg`), add
      -- `init_options = { camelCase = "dashes" }` so lookups still match.
      vim.lsp.config("cssmodules_ls", {
        -- Only the definition/completion side is wanted; vtsls owns hover in
        -- these buffers and answers with the real TypeScript type.
        on_attach = function(client)
          client.server_capabilities.hoverProvider = false
        end,
      })

      local servers = {
        "vtsls",
        "eslint",
        "basedpyright",
        "ruff",
        "lua_ls",
        "jsonls",
        "yamlls",
        "dockerls",
        "marksman",
        "html",
        "cssls",
        "cssmodules_ls", -- goto-definition for `styles.foo` (JS/TS buffers)
        "css_variables", -- cross-file `var(--x)` goto-definition/hover (CSS buffers)
        "tailwindcss",
        "emmet_language_server",
      }

      -- mason-lspconfig maps these names to Mason packages and installs them;
      -- automatic_enable (its default) then calls vim.lsp.enable() for each.
      require("mason-lspconfig").setup({ ensure_installed = servers })

      -- `gd` on a CSS-modules class should land on the class in the .module.css,
      -- not offer a two-item picker. A project that declares `*.module.css` in a
      -- .d.ts shim (most TS apps do) makes vtsls answer the same position with
      -- the shim's index signature, which is never what you wanted. So ask
      -- cssmodules_ls first and jump straight there when it has an answer;
      -- everything else falls through to the normal picker untouched.
      local function goto_definition()
        local clients = vim.lsp.get_clients({
          bufnr = 0,
          name = "cssmodules_ls",
          method = "textDocument/definition",
        })
        if #clients == 0 then
          return Snacks.picker.lsp_definitions()
        end

        local client = clients[1]
        local win = vim.api.nvim_get_current_win()
        local params = vim.lsp.util.make_position_params(win, client.offset_encoding)

        client:request("textDocument/definition", params, function(err, result)
          -- A Location comes back bare; LocationLink[] and Location[] as a list.
          local target = result
          if type(target) == "table" and not (target.uri or target.targetUri) then
            target = target[1]
          end
          if err or not target then
            return Snacks.picker.lsp_definitions()
          end
          vim.cmd("normal! m'") -- leave a jumplist entry for <C-o>
          vim.lsp.util.show_document(target, client.offset_encoding, { focus = true })
        end, 0)
      end

      -- Runs a specific code action kind without showing the picker. The
      -- server advertises these as `source.*` actions; asking for one by
      -- kind and applying it directly turns a four-keystroke menu walk into
      -- a single binding.
      local function source_action(kind)
        return function()
          vim.lsp.buf.code_action({
            apply = true,
            context = { only = { kind }, diagnostics = {} },
          })
        end
      end

      -- Per-buffer LSP behavior
      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("wsnvim_lsp_attach", { clear = true }),
        callback = function(event)
          local client = vim.lsp.get_client_by_id(event.data.client_id)
          local buf = event.buf

          -- ruff: defer hover to basedpyright
          if client and client.name == "ruff" then
            client.server_capabilities.hoverProvider = false
          end

          -- TypeScript-only actions, bound only where vtsls is attached.
          -- The `.ts` suffix on these kinds is vtsls'/tsserver's own naming,
          -- not a filename — they apply in .tsx and .js buffers too.
          if client and client.name == "vtsls" then
            -- stylua: ignore start
            local ts_map = function(lhs, rhs, desc)
              vim.keymap.set("n", lhs, rhs, { buffer = buf, desc = desc })
            end
            ts_map("<leader>co", source_action("source.organizeImports"), "Organize imports")
            ts_map("<leader>cM", source_action("source.addMissingImports.ts"), "Add missing imports")
            ts_map("<leader>cu", source_action("source.removeUnused.ts"), "Remove unused code")
            ts_map("<leader>cA", source_action("source.fixAll.ts"), "Fix all auto-fixable")
            -- stylua: ignore end
          end

          -- stylua: ignore start
          local map = function(lhs, rhs, desc, mode)
            vim.keymap.set(mode or "n", lhs, rhs, { buffer = buf, desc = desc })
          end
          map("gd", goto_definition, "Goto definition")
          map("gr", function() Snacks.picker.lsp_references() end, "References")
          map("gI", function() Snacks.picker.lsp_implementations() end, "Goto implementation")
          map("gy", function() Snacks.picker.lsp_type_definitions() end, "Goto type definition")
          map("gD", vim.lsp.buf.declaration, "Goto declaration")
          map("<leader>ss", function() Snacks.picker.lsp_symbols() end, "Document symbols")
          map("<leader>sS", function() Snacks.picker.lsp_workspace_symbols() end, "Workspace symbols")
          map("K", function() vim.lsp.buf.hover({ border = "rounded" }) end, "Hover")
          map("gK", function() vim.lsp.buf.signature_help({ border = "rounded" }) end, "Signature help")
          map("<leader>ca", vim.lsp.buf.code_action, "Code action", { "n", "v" })
          map("<leader>cr", vim.lsp.buf.rename, "Rename")
          -- stylua: ignore end
        end,
      })

      -- eslint: fix all on save (runs before conform's format-on-save)
      vim.api.nvim_create_autocmd("BufWritePre", {
        group = vim.api.nvim_create_augroup("wsnvim_eslint_fix", { clear = true }),
        callback = function(event)
          if vim.g.autoformat == false or vim.b[event.buf].autoformat == false then
            return
          end
          local clients = vim.lsp.get_clients({ bufnr = event.buf, name = "eslint" })
          if #clients > 0 then
            vim.cmd("LspEslintFixAll")
          end
        end,
      })
    end,
  },

  -- Lua dev environment for editing this config
  {
    "folke/lazydev.nvim",
    ft = "lua",
    opts = {
      library = {
        { path = "${3rd}/luv/library", words = { "vim%.uv" } },
        { path = "snacks.nvim", words = { "Snacks" } },
        { path = "lazy.nvim", words = { "LazyVim" } },
      },
    },
  },
}
