# CSS modules navigation and inline colours

`gd` on `styles.foo` in a component had nowhere useful to go: cssls never sees
the JS buffer, and vtsls only knows the import through whatever `*.module.css`
type shim the project ships. cssmodules-language-server closes exactly that
gap — it attaches to JS/TS buffers only, reads the imported stylesheet, and
answers `textDocument/definition` with the real `.foo` rule. Its hover is
disabled on attach because vtsls already answers hover in those buffers with
the actual TypeScript type.

Upstream's documented workaround for overlapping with TypeScript's
go-to-definition is to disable cssmodules_ls's `definitionProvider`, which
throws away the one feature we wanted it for. Measured instead: with no type
shim present vtsls returns nothing for `styles.foo` and there is no overlap at
all; with a shim — which most TS apps have — it returns the shim's index
signature, so `gd` would pop a two-item picker whose second entry is never the
answer. So `gd` now asks cssmodules_ls first and jumps straight to its result
when it has one, falling back to the normal picker otherwise. Behaviour
everywhere else, including into `.d.ts` files, is unchanged.

Inline colours go to nvim-highlight-colors in `virtual` render mode: a swatch
in front of the value, source text left its normal colour. It resolves
`var(--token)` usages back to the declared value, which is the part cssls
cannot do — measured, cssls's `textDocument/documentColor` returns entries only
for literal colours (including the variable's own declaration line) and nothing
for any `var()` usage. That is why Neovim 0.12's native `vim.lsp.document_color`
is not used here: it would render strictly less, and doubling up with the plugin
would just draw two swatches on the literals.

The plugin's variable resolution is buffer-local — it scans the current buffer
for the declaration, so a `var(--x)` whose token lives in a shared `tokens.css`
gets no swatch. css-variables-language-server covers that case from the other
side: it indexes the whole project, so on a cross-file token `gd` jumps to the
declaration and `K` reports its value. It answers `textDocument/definition` on
CSS buffers where cssls returns nothing, so the two do not collide.
