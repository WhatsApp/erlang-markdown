# markdown_ex_doc parity

This fork tracks ExDoc v0.40.4 while using the local Erlang markdown parser
as its production Markdown engine. The config structs, CLI, BEAM retrieval,
Erlang/Elixir language modules, source URLs, formatter pipeline, Markdown
formatter and mix docs task are ported from upstream. Legacy raw-chunk callers
remain supported. See [UPSTREAM.md](UPSTREAM.md) for provenance.

At 93ea7da, a fresh OTP 29.1.1 / Elixir 1.20.4 build passes all 376 ExUnit tests
and formatting. This includes 135 new exact EarmarkParser 1.4.46 fixtures for
emphasis, attributes, entities, paragraph interruption and table whitespace,
alongside the retained paragraph/list fixtures and config/CLI regressions.
All 70 earlier compatibility probes still match. A broader 136-case probe has
one open padded-reference-label difference; its complete comparison fails.
Compilation and tests pass with warnings-as-errors; makeup_c 0.1.1 still emits
its existing uppercase-sigil deprecation when the dependency is compiled.
Core/debug sources, tests, build inputs and frontend assets are unchanged.

The self-doc reference is the verified v0.40.4 ex_doc_otp_29 escript. Both
engines render the same 162 BEAMs and compiler Docs chunks, two extras and
config. Each writes 180 files, including 168 HTML pages and an EPUB with 172
entries. The EPUB archive and every entry are byte-identical. HTML main
content agrees on all 168 pages, EPUB body content on all 166 pages, and
sidebar/search payloads are identical. Every complete file is compared.

Strict self-doc parity still fails on four frontend assets and the 168 files
naming them: HTML JavaScript, Erlang CSS and the two Lato latin-ext fonts.
Building upstream's unchanged asset sources attributes these differences to
newer handlebars, swup, @swup/a11y-plugin and @fontsource/lato dependencies.
The newer dependencies remain; the differences are recorded, not exempted.
Both engines use SOURCE_DATE_EPOCH=946684800 and a pinned libc time(), because
OTP zip otherwise puts the wall clock into EPUB entries.

Both independent source-whitespace assertions still fail: for the retained
unknown-language fixture, both ExDoc engines omit the final newline after
second. The core HTML renderer preserves it. The assertions and raw failing
records remain unchanged in meaning. A missing EPUB metadata entry and
empty output from both renderers also fail the respective comparison checks.

OTP 29 source comparisons use its actual v0.40.4 ex_doc_otp_28 release escript,
verified against source and release checksums. Both escripts have the same
recorded JSON key order on OTP 29.1.1. All 38 documentation sets are frozen
with their Makefile arguments and have been attempted. Their identical
prepared source tree contains 13,244 files; its fingerprint is unchanged after
rendering. Missing Jinterface metadata, system guides and the top-level module
index were generated with OTP's own Makefile recipes. Both runtimes now receive
the source-only module paths and three crypto native libraries from the pinned
OTP 29.1.1 image, after verifying identical crypto BEAM code. Each renderer builds
its own complete OTP directory tree, with the top-level index generated last.

All 38 paired builds now succeed and retain 2,583 files per renderer. Six sets
have only known frontend differences (dialyzer, eldap, ftp, os_mon, parsetools
and tftp); 32 have other differences. Strict parity remains 0/38. The adapter
repairs remove 45 previously unequal shared files from the non-asset difference
inventory, leaving 189, plus differing EDoc search and SNMP sidebar payloads.

The adapter now handles permissive/escaped emphasis, literal entities,
indented-code interruption, repeated attribute values and Unicode table padding.
Whole-output validation also caught and repaired lost anchor attributes and
hard breaks. Fragment reparsing includes only relevant reference definitions:
the initial ERTS slowdown (253.6 seconds) falls to 33.5 seconds. The entire final
round takes 98.5 seconds versus 93.9 before these changes; no throughput gain is
claimed from these single runs.

Remaining differences include loose lists and blocks after fences, HTML
comments/autolinks, code tabs, headerless tables and padded reference labels.
The historical title matrix now matches 31/38 cases; literal entities are fixed.
Warning locations still differ, and seven self-doc unclosed-fence
warnings are emitted only by Earmark. Full inputs, expected/actual output, failed
attempts and commands are retained under the md-7 harness's
experiments/018-otp-runtime-parity directory.

The required sequence remains self-docs, OTP source docs, then all top 100 Hex
packages by total downloads. Hex ranking/date/versions and package builds are
still pending (0/100), including actual Elixir package validation. This is an
incomplete parity report.

In the table below, "done" means the feature is implemented, not that all of its
output matches upstream. The fork boundaries are listed in [UPSTREAM.md](UPSTREAM.md).

| Feature | Status | Notes |
| --- | --- | --- |
| Markdown parser adapter | partial | Same-VM Erlang parser with ExDoc-specific dialect handling; the core CommonMark/GFM behavior is unchanged. |
| Emphasis and attributes | partial | Reference fixtures cover whitespace and escaped delimiters, nested inline elements, repeated values, hard breaks and anchor IDs. Full OTP dialect parity remains open. |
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
| Autolinks | done | Doc-reference autolinking ported from upstream (`Markdown.ExDoc.Refs`, `Markdown.ExDoc.Autolink`, `Markdown.ExDoc.Language` + `Markdown.ExDoc.Language.Erlang`, run via `Markdown.ExDoc.Formatter`; direct legacy callers use `Markdown.ExDoc.Autolinker`). Inline-code refs (`` `fn/arity` ``, `` `mod:fn/arity` ``, `` `t:type/arity` ``, `` `c:cb/arity` ``, `` `m:module` ``), autoimported BIFs, built-in types, custom `` [text](`ref`) `` links, relative extra links, and Erlang typespec references all resolve; unresolved refs are left unlinked (or removed + warned for custom links). |
| Admonitions | partial | ExDoc-style blockquote admonitions (`> #### Warning {: .warning}` and sibling classes) are normalized to upstream-shaped `<section role="note" class="admonition ...">` AST. |
| Makeup highlighting | partial | Erlang, Elixir, HTML 1.0.0 and C 0.1.1 lexers start with the application; shell aliases use the upstream shell lexer. Group IDs use v0.40.4's reproducible prefix. An ExDoc-only token adapter matches the retained HTML attribute/comment/entity fixtures without changing their source bytes. Unknown languages pass through unchanged; source newline fidelity remains open. |
| Runtime asset hooks | done | `before_closing_head_tag`, `before_closing_body_tag`, and `before_closing_footer_tag` from `docs.config` are threaded through the CLI and normalized (`{m,f,a}` \| map \| arity-1 fn, mirroring upstream `normalize_callback/1`) into the head/body/footer templates. This is how custom runtime JS/CSS (KaTeX, Mermaid, Vega-Lite, etc.) is injected. |
| KaTeX | done | Following the upstream model, ExDoc renders no math itself: inline `$x$` and display `$$…$$` are preserved as source notation by the adapter, and a KaTeX runtime is enabled by injecting `renderMathInElement` via `before_closing_head_tag`/`before_closing_body_tag` (it listens on the bundled `exdoc:loaded` event). |
| Mermaid | done | Following the upstream model, a `mermaid` fence renders as `<pre><code class="mermaid">` (adapter emits the class; the highlight pass leaves unknown languages untouched), matching the `pre code.mermaid` runtime selector. The Mermaid runtime is enabled via `before_closing_body_tag` using the same upstream runtime hook. |
| Cheatsheet | done | `.cheatmd` extras are recognized, render on `page-cheatmd`, expose the print action, and wrap H2/H3 ranges with upstream-shaped `<section class="h2">` / `<section class="h3">` cheatsheet sections while preserving autolink/highlight order. |
| Livebook | partial | Output comments mark code blocks with the `output` class. `.livemd` extras expose the Run in Livebook badge and copy the source download; a regression checks both. Full Livebook corpus parity has not been established. |
| Dark/light theme | partial | Upstream theme assets are shipped. Interactive browser behavior is not established by the command-based comparison. |
| ePub | done | Archives include metadata, nav, title, extras, modules and assets, and `.build.epub` names the archive. Highlighting uses upstream's `<samp>` tokens. With the same pinned wall clock, the self-doc archive is byte-identical to the reference. |
| List tightness | partial | Source padding, mixed/padded task markers, marker-only openers and bare-dash setext continuations match the retained fixtures. OTP still exposes loose-list and fenced-block continuation differences. |
