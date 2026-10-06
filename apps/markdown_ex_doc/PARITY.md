# markdown_ex_doc parity

This fork tracks upstream ExDoc behavior while using the local Erlang
markdown parser as the only production markdown engine.

The current reference is ExDoc **v0.40.4**, using its `ex_doc_otp_29` release
escript on OTP 29.1.1 / Elixir 1.20.4. The reference and fork render the same
162 parser BEAM files, their exact compiler `Docs` chunks, two extras, and
`docs.config`. Both generate the same 168 HTML page names and an EPUB containing
all 162 modules. Exact commands, inputs, output trees and comparison results are
retained under the md-7 harness's `experiments/013-exdoc-upgrade/` directory.

The v0.40.4 update's package links, Makeup group IDs, `api_reference_noindex`,
EPUB identifier and `SOURCE_DATE_EPOCH` metadata agree with the reference.
ExUnit passes 103 tests; the frontend passes 24 tests, including upstream's five
navigation tests. Two frontend builds produce the same 16 assets.

Full output parity remains partial: no HTML page is byte-identical, the exact
main-element tag/attribute and text comparisons each agree on 1/168 pages, and
decoded sidebar/search payloads differ. Exact `<pre>` text agrees on 161/168
pages. The reference emits 55 warnings and the fork 48, including unresolved doc
references and README links to files outside the two-extra fixture; the reference
also warns about seven unclosed fences. Both render commands exit 0.

An additional strict source-whitespace assertion exits 1: both renderers emit
`"  first\n    second"` for a fenced block whose source ends in `\n`. Its failed
records and the complete comparison result are retained; code whitespace is not
normalized away. This is separate from the parser HTML/Pandoc comparator.
The parser's HTML renderer retains that newline, as a separate diagnostic confirms.

In the table below, "done" means the feature is implemented, not that all of its
output matches upstream. The fork boundaries are listed in [UPSTREAM.md](UPSTREAM.md).

| Feature | Status | Notes |
| --- | --- | --- |
| Markdown parser adapter | done | Same-VM Erlang parser adapter covers CommonMark plus current GFM extensions. |
| Inline code | done | Inline code spans are tagged `<code class="inline">` to match EarmarkParser, so ExDoc's `code.inline` styling applies. |
| Extras | done | Markdown extras render as standalone pages with upstream-shaped `top-content`, `heading-with-actions`, source `icon-action`, and `bottom-actions` previous/next navigation. URL-only extras are excluded from local previous/next navigation. |
| Main page | done | When `:main` resolves to an extra, `index.html` is an immediate redirect to that extra's standalone page. Otherwise the API index is used. |
| Module pages | partial | Compiler `Docs` chunks for EEP-59 `-doc` / `-moduledoc` attributes feed the retriever as `text/markdown`, including `markdown`'s prose moduledoc. All 162 module page names agree with the reference; content differences remain. |
| API Reference page | done | `api-reference.html` uses the upstream template and module summary rows; README-as-index works when configured as `:main`. `api_reference_noindex` defaults to false and, when enabled, adds noindex to the API page without changing module-page indexing. |
| Function/type specs | done | Type and function declarations are hydrated from BEAM abstract code, render as upstream-shaped `<div class="specs"><pre>…</pre></div>` blocks, and run through the Erlang typespec autolinker so local, remote, and built-in types link like upstream ExDoc. |
| Per-entry source links | done | Function/type/callback details render upstream-shaped "View Source" `icon-action` links using compiler `source_path` plus each entry's `source_anno`. |
| Not-found page | done | `404.html` is generated with the normal shell, `noindex`, and an API Reference link when enabled. |
| Asset bundle | done | Built HTML CSS, JS, and referenced fonts from `formatters/html/dist` copy into `doc/dist/`; the fork now copies only the selected `proglang` CSS and referenced HTML assets. |
| Head/footer template | done | Upstream head, sidebar, and footer templates are compiled and wrap every page (`body-wrapper`/`main`/`content-inner` opened by the sidebar shell, closed by the footer). |
| Sidebar shell | done | Upstream `sidebar_template.eex` ported verbatim; pages emit the real navigation/search shell (`#sidebar`, `#sidebar-list-nav`, `.top-search`). |
| Sidebar JSON | done | `create_sidebar_items/4` emits real `sidebarNodes` (API Reference, modules with Types/Functions/Callbacks node groups, extras, and external URL nodes) via `Markdown.ExDoc.Utils.to_json/1`. Stale payloads are pruned each run. |
| Search index | done | `search.html` and `search_data-*.js` are generated and stale payloads are pruned. Search records cover modules, doc entries, extras, and H2/H3 section splitting for both extras and EEP-59 markdown docs. Opaque type entries keep the upstream `"opaque"` item type. |
| Reference-style links | done | Markdown link and image references resolve through document definitions instead of rendering fallback literal reference text. |
| Autolinks | done | Doc-reference autolinking ported from upstream (`Markdown.ExDoc.Refs`, `Markdown.ExDoc.Autolink`, `Markdown.ExDoc.Language` + `Markdown.ExDoc.Language.Erlang`, run via `Markdown.ExDoc.Autolinker`). Inline-code refs (`` `fn/arity` ``, `` `mod:fn/arity` ``, `` `t:type/arity` ``, `` `c:cb/arity` ``, `` `m:module` ``), autoimported BIFs, built-in types, custom `` [text](`ref`) `` links, relative extra links, and Erlang typespec references all resolve; unresolved refs are left unlinked (or removed + warned for custom links). |
| Admonitions | partial | ExDoc-style blockquote admonitions (`> #### Warning {: .warning}` and sibling classes) are normalized to upstream-shaped `<section role="note" class="admonition ...">` AST. |
| Makeup highlighting | done | Formatter-side highlighting runs after autolinking via `Markdown.ExDoc.DocAST.highlight/3`, using Makeup's Erlang/Elixir lexer packages and upstream's shell-prompt lexer behavior. Group IDs use v0.40.4's reproducible prefix, preserving an explicit lexer prefix. Generated pages emit `class="makeup erlang"` token spans; unknown languages pass through unchanged. |
| Runtime asset hooks | done | `before_closing_head_tag`, `before_closing_body_tag`, and `before_closing_footer_tag` from `docs.config` are threaded through the CLI and normalized (`{m,f,a}` \| map \| arity-1 fn, mirroring upstream `normalize_callback/1`) into the head/body/footer templates. This is how custom runtime JS/CSS (KaTeX, Mermaid, Vega-Lite, etc.) is injected. |
| KaTeX | done | Following the upstream model, ExDoc renders no math itself: inline `$x$` and display `$$…$$` are preserved as source notation by the adapter, and a KaTeX runtime is enabled by injecting `renderMathInElement` via `before_closing_head_tag`/`before_closing_body_tag` (it listens on the bundled `exdoc:loaded` event). |
| Mermaid | done | Following the upstream model, a `mermaid` fence renders as `<pre><code class="mermaid">` (adapter emits the class; the highlight pass leaves unknown languages untouched), matching the `pre code.mermaid` runtime selector. The Mermaid runtime is enabled via `before_closing_body_tag` or the `markdown_ex_doc` `with_mermaid` convenience, which feeds the same hook. |
| Cheatsheet | done | `.cheatmd` extras are recognized, render on `page-cheatmd`, expose the print action, and wrap H2/H3 ranges with upstream-shaped `<section class="h2">` / `<section class="h3">` cheatsheet sections while preserving autolink/highlight order. |
| Livebook | partial | Livebook output comments before fenced code mark the following code block with the `output` class; full `.livemd` rendering is not ported yet. |
| Dark/light theme | partial | Upstream theme assets are shipped. Interactive browser behavior is not established by the command-based comparison. |
| ePub | partial | Real `<project>.epub` archives include metadata, nav, title, extras, modules and assets. The project/version identifier and `SOURCE_DATE_EPOCH` modification time match v0.40.4. Full archive byte/content parity remains unestablished. |
| List tightness | done | Tight list items render without paragraph wrappers, matching upstream spacing; loose lists keep their `<p>` wrappers. |
