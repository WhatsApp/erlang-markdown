# Markdown Adapter Design

`markdown_ex_doc` uses the sibling Erlang `markdown` application directly in
the same BEAM VM. There is no port, NIF, shell-out, or second markdown parser.

## Public surface

- `MarkdownExDoc.MarkdownAdapter.to_ast/2` implements the `ExDoc.Markdown`
  behaviour expected by upstream ExDoc.
- `MarkdownExDoc.MarkdownAdapter.as_ast/2` exposes the
  `EarmarkParser.as_ast/2`-shaped tuple result (`{:ok | :error, ast,
  messages}`) for callers that still expect it.
- `MarkdownExDoc.MarkdownAdapter.available?/0` returns true when the Erlang
  `:markdown` application is loadable.

## Build wiring

`mix test` prepends `_build/default/lib/*/ebin` to the code path; when those
beams are missing, it first runs `rebar3 compile` at the umbrella root. That
keeps Mix from evaluating the sibling rebar config as a dependency while still
testing the adapter against the compiled umbrella application.

The umbrella's local `plugins/rebar3_ex_doc/` provider hands work off here via
the `mix markdown_ex_doc` task (`Mix.Tasks.MarkdownExDoc`). The task uses the
same `prepare_umbrella` shape as `mix test` — prepend umbrella ebins, call
`rebar3 compile` if `:markdown` isn't loadable yet — then delegates to
`MarkdownExDoc.CLI.main/1` with the upstream `ExDoc.CLI`-shaped argv
(`[project, version, ebin_dir | switches]`).

## Options

- `:gfm` (boolean, default `true`) — turns on GFM constructs (tables,
  strikethrough, task lists, footnotes, autolink literal).
- `:math` (boolean, default `true`) — enables `math_text` and `math_flow`
  constructs so `$x$` and `$$...$$` parse as math. The HTML AST step rewrites
  math back to its source notation, matching the behaviour upstream ExDoc
  applies to EarmarkParser's intermediate math nodes.
- `:file` (string, default `"nofile"`) — surfaced to `IO.warn/2` when the
  parser reports messages.

## MDAST to HTML AST mapping

The adapter converts MDAST records into ExDoc's "post-fixup" HTML AST
tuples — i.e. `{atom_tag, [{atom_attr, string_value}, ...], children,
%{}}`. The contract mirrors what upstream `ExDoc.Markdown.Earmark.to_ast/2`
returns after its own `fixup/1` pass. Downstream formatters can keep
expecting that shape unchanged.

Covered today:

- block: paragraph, heading, blockquote, fenced code (with language class),
  ordered/unordered list (with `start` attribute), list item with task-list
  state (`class: "checked" | "unchecked"`), thematic break, GFM table with
  `<thead>`/`<tbody>` and `text-align` styles per column, footnote
  definition (as `<section class="footnote-definition">`), raw HTML block
- inline: text, emphasis, strong, inline code, link (with `title`), image
  (with `title`), hard break, GFM strikethrough (`<del>`), inline math
  (rewritten to `$value$`), flow math (rewritten to `$$\nvalue\n$$`),
  footnote reference, raw HTML
- link/image reference and link definition: references collapse to bare
  `[label][id]` text and definitions are dropped from output. A full
  reference-resolution pass is planned alongside the retriever port.

Not yet covered (tracked for follow-up):

- ExDoc's admonition blockquote `fixup` (converting `> ### warning` into
  `<section role="note" class="admonition">`).
- ExDoc's Livebook output `fixup` (annotating `pre > code` after a
  `<!-- livebook:{"output":true} -->` comment).
- HTML comment passthrough as `{:comment, _, _, %{comment: true}}` tuples.
- MDX-specific nodes (jsx flow/text, mdx flow/text expression, esm).
- YAML/TOML frontmatter blocks.

These additions will land in subsequent slices alongside the retriever and
HTML formatter port; their absence does not block the spike contract.
