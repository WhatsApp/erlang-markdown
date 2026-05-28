# markdown_ex_doc parity

This fork tracks upstream ExDoc behavior while using the local Erlang
markdown parser as the only production markdown engine.

| Feature | Status | Notes |
| --- | --- | --- |
| Markdown parser adapter | done | Same-VM Erlang parser adapter covers CommonMark plus current GFM extensions. |
| Extras | done | Markdown extras render as standalone pages; configured main extra renders at `index.html`. |
| Main page | done | `:main` from config selects the index extra when present, otherwise the API index. |
| Module pages | partial | Compiler `Docs` chunks for EEP-59 `-doc` / `-moduledoc` attributes now feed the retriever as `text/markdown`, so real function docs render through the local adapter in module pages, summaries, search data, and H2/H3 section anchors. The current corpus has function docs but no prose moduledoc for `markdown` itself. |
| API Reference page | done | `api-reference.html` is generated with the upstream API reference template and module summary rows; README-as-index still works when configured as `:main`. |
| Asset bundle | done | Pinned upstream HTML CSS, JS, and fonts copy into `doc/dist/`. |
| Head/footer template | done | Upstream head, sidebar, and footer templates are compiled and wrap every page (`body-wrapper`/`main`/`content-inner` opened by the sidebar shell, closed by the footer). |
| Sidebar shell | done | Upstream `sidebar_template.eex` ported verbatim; pages emit the real navigation/search shell (`#sidebar`, `#sidebar-list-nav`, `.top-search`). |
| Sidebar JSON | done | `create_sidebar_items/4` emits real `sidebarNodes` (API Reference, modules with Types/Functions/Callbacks node groups, extras, and external URL nodes) via a ported `ExDoc.Utils.to_json/1`. Stale payloads are pruned each run. |
| Search index | partial | `search.html` and `search_data-*.js` are generated and stale payloads are pruned. Search records cover modules, doc entries, extras, and H2/H3 section splitting for both extras and EEP-59 markdown docs. |
| Reference-style links | done | Markdown link and image references resolve through document definitions instead of rendering fallback literal reference text. |
| Autolinks | done | Doc-reference autolinking ported from upstream (`ExDoc.Refs`, `ExDoc.Autolink`, `ExDoc.Language` + `ExDoc.Language.Erlang`, run via `ExDoc.Autolinker`). Inline-code refs (`` `fn/arity` ``, `` `mod:fn/arity` ``, `` `t:type/arity` ``, `` `c:cb/arity` ``, `` `m:module` ``), autoimported BIFs, built-in types, custom `` [text](`ref`) `` links, and relative extra links all resolve; unresolved refs are left unlinked (or removed + warned for custom links). Typespec autolinking (`autolink_spec`) is deferred until rendered specs land. |
| Admonitions | partial | ExDoc-style blockquote admonitions (`> #### Warning {: .warning}` and sibling classes) are normalized to upstream-shaped `<section role="note" class="admonition ...">` AST. |
| Makeup highlighting | done | Formatter-side highlighting runs after autolinking via `ExDoc.DocAST.highlight/3`, using Makeup's Erlang/Elixir lexer packages and the upstream shell-prompt lexer behavior. Generated module and extra pages emit `class="makeup erlang"` token spans; unknown languages pass through unchanged. |
| KaTeX | pending | Math source notation is preserved; KaTeX rendering is not wired yet. |
| Mermaid | pending | Mermaid fenced block rendering is not wired yet. |
| Cheatsheet | pending | `.cheatmd` rendering is not ported yet. |
| Livebook | partial | Livebook output comments before fenced code mark the following code block with the `output` class; full `.livemd` rendering is not ported yet. |
| Dark/light theme | partial | Upstream theme assets load; the full UI shell is pending. |
| ePub | pending | The ePub formatter still emits a placeholder file. |
