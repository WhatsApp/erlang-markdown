# markdown_ex_doc parity

This fork tracks upstream ExDoc behavior while using the local Erlang
markdown parser as the only production markdown engine.

Status below is grounded in a reference-vs-fork render comparison: the pinned
upstream ExDoc (v0.40.3) escript and the fork are each run over the **same**
generated chunks / `docs.config` for the `markdown` project, then the output
trees are diffed (structure, visible HTML shape, generated assets, and decoded
sidebar/search payloads). Byte-for-byte output parity is not the goal of the
current fork; the open visible or behavioral items are flagged below.

| Feature | Status | Notes |
| --- | --- | --- |
| Markdown parser adapter | done | Same-VM Erlang parser adapter covers CommonMark plus current GFM extensions. |
| Inline code | done | Inline code spans are tagged `<code class="inline">` to match EarmarkParser, so ExDoc's `code.inline` styling applies. |
| Extras | done | Markdown extras render as standalone pages with upstream-shaped `top-content`, `heading-with-actions`, source `icon-action`, and `bottom-actions` previous/next navigation. URL-only extras are excluded from local previous/next navigation. |
| Main page | done | When `:main` resolves to an extra, `index.html` is an immediate redirect to that extra's standalone page. Otherwise the API index is used. |
| Module pages | partial | Compiler `Docs` chunks for EEP-59 `-doc` / `-moduledoc` attributes now feed the retriever as `text/markdown`, so real function docs render through the local adapter in module pages, summaries, search data, and H2/H3 section anchors. The current corpus has function docs but no prose moduledoc for `markdown` itself. |
| API Reference page | done | `api-reference.html` is generated with the upstream API reference template and module summary rows; README-as-index still works when configured as `:main`. Renders byte-identical to upstream after version/digest normalization. |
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
| Makeup highlighting | done | Formatter-side highlighting runs after autolinking via `Markdown.ExDoc.DocAST.highlight/3`, using Makeup's Erlang/Elixir lexer packages and the upstream shell-prompt lexer behavior. Generated module and extra pages emit `class="makeup erlang"` token spans; unknown languages pass through unchanged. |
| Runtime asset hooks | done | `before_closing_head_tag`, `before_closing_body_tag`, and `before_closing_footer_tag` from `docs.config` are threaded through the CLI and normalized (`{m,f,a}` \| map \| arity-1 fn, mirroring upstream `normalize_callback/1`) into the head/body/footer templates. This is how custom runtime JS/CSS (KaTeX, Mermaid, Vega-Lite, etc.) is injected. |
| KaTeX | done | Following the upstream model, ExDoc renders no math itself: inline `$x$` and display `$$…$$` are preserved as source notation by the adapter, and a KaTeX runtime is enabled by injecting `renderMathInElement` via `before_closing_head_tag`/`before_closing_body_tag` (it listens on the bundled `exdoc:loaded` event). |
| Mermaid | done | Following the upstream model, a `mermaid` fence renders as `<pre><code class="mermaid">` (adapter emits the class; the highlight pass leaves unknown languages untouched), matching the `pre code.mermaid` runtime selector. The Mermaid runtime is enabled via `before_closing_body_tag` or the `markdown_ex_doc` `with_mermaid` convenience, which feeds the same hook. |
| Cheatsheet | done | `.cheatmd` extras are recognized, render on `page-cheatmd`, expose the print action, and wrap H2/H3 ranges with upstream-shaped `<section class="h2">` / `<section class="h3">` cheatsheet sections while preserving autolink/highlight order. |
| Livebook | partial | Livebook output comments before fenced code mark the following code block with the `output` class; full `.livemd` rendering is not ported yet. |
| Dark/light theme | partial | Upstream theme assets load; the full UI shell is pending. |
| ePub | partial | The EPUB formatter now writes a real `<project>.epub` archive with package metadata, nav, title, extra pages, module pages, and EPUB CSS/JS assets. Full byte/content parity with upstream EPUB output is still pending. |
| List tightness | done | Tight list items render without paragraph wrappers, matching upstream spacing; loose lists keep their `<p>` wrappers. |
