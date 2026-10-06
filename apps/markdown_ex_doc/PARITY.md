# markdown_ex_doc parity

This fork tracks upstream ExDoc behavior while using the local Erlang
markdown parser as the only production markdown engine.

The current reference is ExDoc **v0.40.4**, using its `ex_doc_otp_29` release
escript on OTP 29.1.1 / Elixir 1.20.4. The reference and fork render the same
162 parser BEAM files, their exact compiler `Docs` chunks, two extras, and
`docs.config`. Both generate the same 168 HTML page names and an EPUB containing
all 162 modules. Exact commands, inputs, output trees and comparison results are
retained under the md-7 harness's `experiments/016-exdoc-complete-output/` directory.

The v0.40.4 update's package links, Makeup group IDs, `api_reference_noindex`,
EPUB identifier and `SOURCE_DATE_EPOCH` metadata agree with the reference.
At `69f4946`, a fresh build passes all 184 ExUnit tests, including 70 exact
reference-output fixtures and an HTML-token source-byte check. Tests that
asserted fork-only behavior (an API-reference `index.html`, `docs_config.js`,
glob-based stale-file pruning) now assert upstream's redirect and `.build`
behavior instead. The unchanged frontend retains its 24 passing tests and two
matching builds of all 16 assets from `3b68283`. Compile and tests pass with
`--warnings-as-errors`; the latest
`makeup_c` 0.1.1 dependency emits an uppercase-sigil deprecation during its build.

Full output parity remains open, now only for frontend assets. Both engines
write the same 180 file names. `.build`, `.build.epub`, `index.html`, the
sidebar and search payloads, three shared fonts and the whole `markdown.epub`
(all 172 entries) are byte-identical. EPUB archives embed `zip` entry times
from the wall clock, which OTP's `zip` takes from `calendar:local_time/0`
rather than `SOURCE_DATE_EPOCH`; two reference runs seconds apart produce
different archives. Both renderers therefore run with the same pinned libc
`time()` (and the same `SOURCE_DATE_EPOCH`). The no-exclusion complete
comparison **fails** on four assets — `html-*.js`, `html-erlang-*.css` and the
400/700 Lato latin-ext `.woff2` files — and on 167 pages plus `.build`, all of
which are byte-identical after substituting those four revved filenames.

The frontend sources (`assets/js`, `css`, `build`, `fonts`, `test`) are
identical to v0.40.4. Built with v0.40.4's `package-lock.json`, they reproduce
the release's HTML and EPUB `dist` files exactly; built with this fork's
lockfile, they reproduce the committed `dist` exactly. Upgrading one dependency
at a time from the release lockfile attributes the JavaScript to handlebars
4.7.10, swup 4.10.0 and @swup/a11y-plugin 5.2.1, and the CSS and latin-ext
fonts to @fontsource/lato 5.3.0; esbuild 0.28.2 and Inconsolata 5.3.0 change no
output. Byte parity for these files would require the release's older
dependencies, which conflicts with keeping every dependency at its latest
stable release. This is recorded as an open conflict, not an exemption.

Content-level checks also pass: HTML main elements including footers agree on
168/168 pages and EPUB bodies on 166/166, with the producer and empty-attribute
exceptions no longer needed; a negative fixture still proves that a missing EPUB
metadata entry fails that check. Reference-style links and images carry Earmark's
`title=""` when their definition has no title; 30 new fixtures cover the link
forms where the engines now agree. Earmark keeps title escapes and entities
verbatim, ignores titles on the next line or followed by spaces or `()`, and
keeps angle-bracket inline destinations literally; those remain open cases.
Rendering warnings name the same references, but location formatting differs
and seven unclosed-fence warnings come only from Earmark. Both render commands
exit 0.

An additional strict source-whitespace assertion exits 1: both renderers emit
`"  first\n    second"` for a fenced block whose source ends in `\n`. Its failed
records and the complete comparison result are retained; code whitespace is not
normalized away. This is separate from the parser HTML/Pandoc comparator.
A stage trace shows where each engine loses it: EarmarkParser's AST already
lacks it, while the parser's mdast `code` value omits the closing line ending by
design and the ExDoc adapter maps that value as Earmark does. The parser's HTML
renderer retains the newline. Restoring it in the adapter would break reference
equality for every fenced block, so the assertion stays failing.
Shell fences now retain their final newline through the registered shell lexer;
this does not resolve the unknown-language fixture above.

The required comparison sequence remains self-docs, Erlang/OTP 29 source docs,
then all 100 Hex packages by total downloads. The latter two stages have not been
run, and the Hex ranking and exact package versions have not yet been frozen.

In the table below, "done" means the feature is implemented, not that all of its
output matches upstream. The fork boundaries are listed in [UPSTREAM.md](UPSTREAM.md).

| Feature | Status | Notes |
| --- | --- | --- |
| Markdown parser adapter | done | Same-VM Erlang parser adapter covers CommonMark plus current GFM extensions. |
| Inline code | done | Inline spans use `<code class="inline">` and Earmark's whitespace folding, including line breaks. This behavior is confined to the ExDoc adapter. |
| Extras | done | The upstream EEx template supplies exact page whitespace, source links, and previous/next navigation. The self-doc README and feature pages now match the reference main elements. URL-only extras are excluded from local previous/next navigation. |
| Main page | done | As upstream, `index.html` and any configured `redirects` use the release's redirect template, warning when the target page does not exist. A `:main` naming an extra by file name still resolves to that extra's page. |
| Module pages | partial | Compiler `Docs` chunks for EEP-59 `-doc` / `-moduledoc` attributes feed the retriever as `text/markdown`. All 162 module main sections match in this corpus; complete-page differences remain. |
| API Reference page | done | `api-reference.html` uses the upstream template and module summary rows; README-as-index works when configured as `:main`. `api_reference_noindex` defaults to false and, when enabled, adds noindex to the API page without changing module-page indexing. |
| Function/type specs | done | Declarations from BEAM abstract code render in upstream-shaped spec blocks with typespec autolinks. Opaque types expose only the declaration head; optional callbacks carry the upstream annotation. Entry ordering uses upstream's natural numeric sort. |
| Per-entry source links | done | Function/type/callback details render upstream-shaped "View Source" `icon-action` links using compiler `source_path` plus each entry's `source_anno`. |
| Not-found page | done | `404.html` uses the release's template with the normal shell, `noindex`, and an API Reference link when enabled. |
| Asset bundle | partial | As upstream, the HTML JS, the selected `proglang` CSS, any license files and every `.woff2` font are copied into `doc/dist/` and recorded in `.build`. Four of these files differ from the release because of newer frontend dependencies; see above. |
| Head/footer template | done | Upstream head, sidebar, and footer templates are compiled and wrap every page (`body-wrapper`/`main`/`content-inner` opened by the sidebar shell, closed by the footer). |
| Sidebar shell | done | Upstream `sidebar_template.eex` ported verbatim; pages emit the real navigation/search shell (`#sidebar`, `#sidebar-list-nav`, `.top-search`). |
| Sidebar JSON | done | `create_sidebar_items/4` emits real `sidebarNodes` (API Reference, modules with Types/Functions/Callbacks node groups, extras, and external URL nodes) via `Markdown.ExDoc.Utils.to_json/1`, whose key order is the one recorded inside the reference escript. The previous run's payload is removed through `.build`. The self-doc payload is byte-identical. |
| Search index | done | `search.html` and `search_data-*.js` are generated; the previous payload is removed through `.build`. Search records cover modules, doc entries, extras, and H2/H3 section splitting for both extras and EEP-59 markdown docs. Opaque type entries keep the upstream `"opaque"` item type. The self-doc payload, including its producer, is byte-identical. |
| Reference-style links | done | Markdown link and image references resolve through document definitions instead of rendering fallback literal reference text, with Earmark's `title=""` when the definition has no title. |
| Autolinks | done | Doc-reference autolinking ported from upstream (`Markdown.ExDoc.Refs`, `Markdown.ExDoc.Autolink`, `Markdown.ExDoc.Language` + `Markdown.ExDoc.Language.Erlang`, run via `Markdown.ExDoc.Autolinker`). Inline-code refs (`` `fn/arity` ``, `` `mod:fn/arity` ``, `` `t:type/arity` ``, `` `c:cb/arity` ``, `` `m:module` ``), autoimported BIFs, built-in types, custom `` [text](`ref`) `` links, relative extra links, and Erlang typespec references all resolve; unresolved refs are left unlinked (or removed + warned for custom links). |
| Admonitions | partial | ExDoc-style blockquote admonitions (`> #### Warning {: .warning}` and sibling classes) are normalized to upstream-shaped `<section role="note" class="admonition ...">` AST. |
| Makeup highlighting | partial | Erlang, Elixir, HTML 1.0.0 and C 0.1.1 lexers start with the application; shell aliases use the upstream shell lexer. Group IDs use v0.40.4's reproducible prefix. An ExDoc-only token adapter matches the retained HTML attribute/comment/entity fixtures without changing their source bytes. Unknown languages pass through unchanged; source newline fidelity remains open. |
| Runtime asset hooks | done | `before_closing_head_tag`, `before_closing_body_tag`, and `before_closing_footer_tag` from `docs.config` are threaded through the CLI and normalized (`{m,f,a}` \| map \| arity-1 fn, mirroring upstream `normalize_callback/1`) into the head/body/footer templates. This is how custom runtime JS/CSS (KaTeX, Mermaid, Vega-Lite, etc.) is injected. |
| KaTeX | done | Following the upstream model, ExDoc renders no math itself: inline `$x$` and display `$$…$$` are preserved as source notation by the adapter, and a KaTeX runtime is enabled by injecting `renderMathInElement` via `before_closing_head_tag`/`before_closing_body_tag` (it listens on the bundled `exdoc:loaded` event). |
| Mermaid | done | Following the upstream model, a `mermaid` fence renders as `<pre><code class="mermaid">` (adapter emits the class; the highlight pass leaves unknown languages untouched), matching the `pre code.mermaid` runtime selector. The Mermaid runtime is enabled via `before_closing_body_tag` or the `markdown_ex_doc` `with_mermaid` convenience, which feeds the same hook. |
| Cheatsheet | done | `.cheatmd` extras are recognized, render on `page-cheatmd`, expose the print action, and wrap H2/H3 ranges with upstream-shaped `<section class="h2">` / `<section class="h3">` cheatsheet sections while preserving autolink/highlight order. |
| Livebook | partial | Output comments mark code blocks with the `output` class. `.livemd` extras expose the Run in Livebook badge and copy the source download; a regression checks both. Full Livebook corpus parity has not been established. |
| Dark/light theme | partial | Upstream theme assets are shipped. Interactive browser behavior is not established by the command-based comparison. |
| ePub | done | Archives include metadata, nav, title, extras, modules and assets, and `.build.epub` names the archive. Highlighting uses upstream's `<samp>` tokens. With the same pinned wall clock, the self-doc archive is byte-identical to the reference. |
| List tightness | done | Tight items omit paragraph wrappers and loose items retain them. Source padding, mixed/padded task markers, marker-only openers and bare-dash setext continuations match the reference fixtures, including nested and Unicode input. |
