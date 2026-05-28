# markdown_ex_doc parity

This fork tracks upstream ExDoc behavior while using the local Erlang
markdown parser as the only production markdown engine.

| Feature | Status | Notes |
| --- | --- | --- |
| Markdown parser adapter | done | Same-VM Erlang parser adapter covers CommonMark plus current GFM extensions. |
| Extras | done | Markdown extras render as standalone pages; configured main extra renders at `index.html`. |
| Main page | done | `:main` from config selects the index extra when present, otherwise the API index. |
| Module pages | partial | Edoc chunks render module and doc entries; upstream summary/detail templates are still pending. |
| Asset bundle | done | Pinned upstream HTML CSS, JS, and fonts copy into `doc/dist/`. |
| Head/footer template | partial | Upstream head/footer templates are compiled and wrapped around current MVP bodies; full sidebar shell is pending. |
| Sidebar JSON | pending | Current run writes a stub sidebar payload only so the upstream head assets load. |
| Search index | pending | Search assets are present, but search data and search page generation are not ported yet. |
| Autolinks | pending | Upstream module/function/type autolink pass is not ported yet. |
| Admonitions | pending | Adapter emits raw parsed content; upstream admonition fixup is not ported yet. |
| Makeup highlighting | pending | CSS/JS assets are copied, but formatter-side highlighting is not ported yet. |
| KaTeX | pending | Math source notation is preserved; KaTeX rendering is not wired yet. |
| Mermaid | pending | Mermaid fenced block rendering is not wired yet. |
| Cheatsheet | pending | `.cheatmd` rendering is not ported yet. |
| Livebook | pending | `.livemd` affordances are not ported yet. |
| Dark/light theme | partial | Upstream theme assets load; the full UI shell is pending. |
| ePub | pending | The ePub formatter still emits a placeholder file. |
