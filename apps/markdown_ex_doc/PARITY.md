# markdown_ex_doc parity

This fork tracks upstream ExDoc behavior while using the local Erlang
markdown parser as the only production markdown engine.

| Feature | Status | Notes |
| --- | --- | --- |
| Markdown parser adapter | done | Same-VM Erlang parser adapter covers CommonMark plus current GFM extensions. |
| Extras | done | Markdown extras render as standalone pages; configured main extra renders at `index.html`. |
| Main page | done | `:main` from config selects the index extra when present, otherwise the API index. |
| Module pages | partial | Edoc chunks render through upstream-shaped module, summary, and detail templates, including synopsis rows, detail/docstring sections, source/default/deprecation anchors, and fancy H2/H3 anchors. The retriever now anchors moduledoc and doc-entry H2/H3 headers (upstream `normalize_doc_ast`), so sidebar `sections` populate when headers exist; this corpus' Erlang moduledocs contain none, so they stay empty here. |
| API Reference page | done | `api-reference.html` is generated with the upstream API reference template and module summary rows; README-as-index still works when configured as `:main`. |
| Asset bundle | done | Pinned upstream HTML CSS, JS, and fonts copy into `doc/dist/`. |
| Head/footer template | done | Upstream head, sidebar, and footer templates are compiled and wrap every page (`body-wrapper`/`main`/`content-inner` opened by the sidebar shell, closed by the footer). |
| Sidebar shell | done | Upstream `sidebar_template.eex` ported verbatim; pages emit the real navigation/search shell (`#sidebar`, `#sidebar-list-nav`, `.top-search`). |
| Sidebar JSON | done | `create_sidebar_items/4` emits real `sidebarNodes` (API Reference, modules with Types/Functions/Callbacks node groups, extras, and external URL nodes) via a ported `ExDoc.Utils.to_json/1`. Stale payloads are pruned each run. |
| Search index | partial | `search.html` and `search_data-*.js` are generated and stale payloads are pruned. Search records cover modules, doc entries, extras, and extra H2/H3 section splitting; module/doc-entry sections populate when source docs contain H2/H3 headers. |
| Reference-style links | done | Markdown link and image references resolve through document definitions instead of rendering fallback literal reference text. |
| Autolinks | pending | Upstream module/function/type autolink pass is not ported yet. The current Erlang docs corpus has no edoc link nodes, so corpus-visible coverage needs synthetic docs or a larger fixture. |
| Admonitions | partial | ExDoc-style blockquote admonitions (`> #### Warning {: .warning}` and sibling classes) are normalized to upstream-shaped `<section role="note" class="admonition ...">` AST. |
| Makeup highlighting | pending | CSS/JS assets are copied, but formatter-side highlighting is not ported yet. |
| KaTeX | pending | Math source notation is preserved; KaTeX rendering is not wired yet. |
| Mermaid | pending | Mermaid fenced block rendering is not wired yet. |
| Cheatsheet | pending | `.cheatmd` rendering is not ported yet. |
| Livebook | partial | Livebook output comments before fenced code mark the following code block with the `output` class; full `.livemd` rendering is not ported yet. |
| Dark/light theme | partial | Upstream theme assets load; the full UI shell is pending. |
| ePub | pending | The ePub formatter still emits a placeholder file. |
