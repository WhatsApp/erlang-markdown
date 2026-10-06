# markdown_ex_doc parity

This fork tracks upstream ExDoc behavior while using the local Erlang
markdown parser as the only production markdown engine.

The current reference is ExDoc **v0.40.4**, using its `ex_doc_otp_29` release
escript on OTP 29.1.1 / Elixir 1.20.4. The reference and fork render the same
162 parser BEAM files, their exact compiler `Docs` chunks, two extras, and
`docs.config`. Both generate the same 168 HTML page names and an EPUB containing
all 162 modules. Exact commands, inputs, output trees and comparison results are
retained under the md-7 harness's `experiments/015-exdoc-compatibility/` directory.

The v0.40.4 update's package links, Makeup group IDs, `api_reference_noindex`,
EPUB identifier and `SOURCE_DATE_EPOCH` metadata agree with the reference.
At `403c0b9`, a fresh build passes all 153 ExUnit tests, including 40 exact
reference-output fixtures and an HTML-token source-byte check. No old tests were
removed. The unchanged frontend retains its 24 passing tests and two matching
builds of all 16 assets from `3b68283`. Compile and tests pass with
`--warnings-as-errors`; the latest
`makeup_c` 0.1.1 dependency emits an uppercase-sigil deprecation during its build.

Full output parity remains open. HTML main elements, including their footers,
agree on 168/168 pages; EPUB bodies agree on 166/166 pages. These comparisons
preserve all text and whitespace, except producer attribution, empty `class` and
`title` attributes, and the content hash in the search-index script filename.
Decoded sidebar payloads now agree, and search records and ordering agree after
excluding producer name/version. No complete HTML page is byte-identical.
Exact `<pre>` text agrees on all 168 HTML pages and 166 EPUB pages.

The previously unequal `markdown_mdx_signal`, `markdown_construct_label_end`,
and `markdown_construct_gfm_footnote_definition` content now matches. The ExDoc
adapter handles Earmark's multiword fences, unbalanced brackets inside link code
or HTML tokens, padded/mixed task lists, and marker-only list openers. HTML token
adaptation preserves the release's attribute, comment and entity formatting
while retaining Makeup HTML 1.0.0. The 40 small probes improved from 4 to 40 exact
matches; `compat-final-comparison.json` retains every input and expected/actual
output. These adaptations do not change the native parser or registered lexers.

`parity/comparison-canonical.json` includes an asserted EPUB entry-set check.
A negative fixture verifies that a missing metadata entry fails even when all
shared HTML/XHTML content matches. `parity/artifacts-canonical.json` additionally
compares every complete file and every EPUB entry without exclusions, and retains
full text differences. Both renderers use the same `/rendered` output path in
separate mounts, preventing output-directory strings from skewing that check.
This complete-artifact comparison **fails**: upstream has 180 files and the fork
179, with only 3 byte-equal files. Both EPUBs have the same 172 entries, but only
6 entries are byte-equal. Remaining differences include `.build`/`.build.epub`
manifests, the fork's additional `docs_config.js`, producer metadata, empty
attributes, index serialization, HTML JavaScript/CSS and two Latin-ext fonts.
These differences are pending repairs, not accepted cosmetic exclusions.
The reference emits 55 warnings and the fork 48, including unresolved doc
references, README links outside the two-extra fixture and seven reference-only
unclosed-fence warnings. Both render commands exit 0.

An additional strict source-whitespace assertion exits 1: both renderers emit
`"  first\n    second"` for a fenced block whose source ends in `\n`. Its failed
records and the complete comparison result are retained; code whitespace is not
normalized away. This is separate from the parser HTML/Pandoc comparator.
The parser's HTML renderer retains that newline, as a separate diagnostic confirms.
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
| Main page | done | When `:main` resolves to an extra, `index.html` is an immediate redirect to that extra's standalone page. Otherwise the API index is used. |
| Module pages | partial | Compiler `Docs` chunks for EEP-59 `-doc` / `-moduledoc` attributes feed the retriever as `text/markdown`. All 162 module main sections match in this corpus; complete-page differences remain. |
| API Reference page | done | `api-reference.html` uses the upstream template and module summary rows; README-as-index works when configured as `:main`. `api_reference_noindex` defaults to false and, when enabled, adds noindex to the API page without changing module-page indexing. |
| Function/type specs | done | Declarations from BEAM abstract code render in upstream-shaped spec blocks with typespec autolinks. Opaque types expose only the declaration head; optional callbacks carry the upstream annotation. Entry ordering uses upstream's natural numeric sort. |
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
| Makeup highlighting | partial | Erlang, Elixir, HTML 1.0.0 and C 0.1.1 lexers start with the application; shell aliases use the upstream shell lexer. Group IDs use v0.40.4's reproducible prefix. An ExDoc-only token adapter matches the retained HTML attribute/comment/entity fixtures without changing their source bytes. Unknown languages pass through unchanged; source newline fidelity remains open. |
| Runtime asset hooks | done | `before_closing_head_tag`, `before_closing_body_tag`, and `before_closing_footer_tag` from `docs.config` are threaded through the CLI and normalized (`{m,f,a}` \| map \| arity-1 fn, mirroring upstream `normalize_callback/1`) into the head/body/footer templates. This is how custom runtime JS/CSS (KaTeX, Mermaid, Vega-Lite, etc.) is injected. |
| KaTeX | done | Following the upstream model, ExDoc renders no math itself: inline `$x$` and display `$$…$$` are preserved as source notation by the adapter, and a KaTeX runtime is enabled by injecting `renderMathInElement` via `before_closing_head_tag`/`before_closing_body_tag` (it listens on the bundled `exdoc:loaded` event). |
| Mermaid | done | Following the upstream model, a `mermaid` fence renders as `<pre><code class="mermaid">` (adapter emits the class; the highlight pass leaves unknown languages untouched), matching the `pre code.mermaid` runtime selector. The Mermaid runtime is enabled via `before_closing_body_tag` or the `markdown_ex_doc` `with_mermaid` convenience, which feeds the same hook. |
| Cheatsheet | done | `.cheatmd` extras are recognized, render on `page-cheatmd`, expose the print action, and wrap H2/H3 ranges with upstream-shaped `<section class="h2">` / `<section class="h3">` cheatsheet sections while preserving autolink/highlight order. |
| Livebook | partial | Output comments mark code blocks with the `output` class. `.livemd` extras expose the Run in Livebook badge and copy the source download; a regression checks both. Full Livebook corpus parity has not been established. |
| Dark/light theme | partial | Upstream theme assets are shipped. Interactive browser behavior is not established by the command-based comparison. |
| ePub | partial | Archives include metadata, nav, title, extras, modules and assets. Highlighting uses upstream's `<samp>` tokens. The identifier, reproducible time, 172 entry names and 166 XHTML bodies agree; complete entries still differ. |
| List tightness | done | Tight items omit paragraph wrappers and loose items retain them. Source padding, mixed/padded task markers, marker-only openers and bare-dash setext continuations match the reference fixtures, including nested and Unicode input. |
