-- kulala.nvim: a REST client that runs .http files in a buffer — the thing
-- you otherwise leave the editor for (Postman/Insomnia) when a frontend
-- change needs the API poked at.
--
-- The point of the file format over a GUI client: requests live in the repo
-- next to the code that calls them, so they diff, review, and branch with it.
-- Environment substitution (`{{host}}`) comes from a checked-in
-- http-client.env.json, which keeps per-developer values out of the requests.
--
-- Needs `curl` (everywhere already) and tree-sitter-cli for the http parser;
-- treesitter.lua installs the parser itself.
return {
  "mistweaverco/kulala.nvim",
  -- No `cmd` trigger: kulala registers no user commands at all, it is a pure
  -- Lua API. Loading is by filetype, plus the scratchpad key below.
  ft = { "http", "rest" },
  -- stylua: ignore
  keys = {
    { "<leader>Rs", function() require("kulala").run() end, desc = "Send request", ft = { "http", "rest" } },
    { "<leader>Ra", function() require("kulala").run_all() end, desc = "Send all requests", ft = { "http", "rest" } },
    { "<leader>Rr", function() require("kulala").replay() end, desc = "Replay last request", ft = { "http", "rest" } },
    { "<leader>Ri", function() require("kulala").inspect() end, desc = "Inspect current request", ft = { "http", "rest" } },
    { "<leader>Rt", function() require("kulala").toggle_view() end, desc = "Toggle headers/body view", ft = { "http", "rest" } },
    { "<leader>Rn", function() require("kulala").jump_next() end, desc = "Next request", ft = { "http", "rest" } },
    { "<leader>Rp", function() require("kulala").jump_prev() end, desc = "Prev request", ft = { "http", "rest" } },
    -- Scratchpad is the exception: it opens a throwaway .http buffer, so it
    -- has to be reachable from a buffer that isn't one yet.
    { "<leader>Rb", function() require("kulala").scratchpad() end, desc = "Open REST scratchpad" },
  },
  opts = {
    display_mode = "split",
    -- Responses come back as pretty-printed JSON with the status line kept;
    -- `body` alone hides the status code, which is usually the answer.
    default_view = "body",
    winbar = true,
  },
}
