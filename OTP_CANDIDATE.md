# Erlang/OTP inclusion candidate

This branch, `md-7-otp-candidate`, proposes the `markdown` application in
`apps/markdown` for review as an Erlang/OTP library. It starts from
`maintenance-and-extensions` at `d00463dcccab559fb40ba80d2b86108e7f31f278` and
keeps the existing parser: the work separates tooling, repairs gates, simplifies
dispatch and targets OTP 29. This document states the proposed API, supported
dialects, provenance, compatibility results and what still blocks upstream review.

## Scope

Proposed for OTP: `apps/markdown` only. It contains the parser, the HTML
compiler and the Mdast compiler (162 modules), and its `.app` file depends only on
`kernel` and `stdlib`. The default `rebar3 compile` builds nothing else.

Not proposed for OTP: `markdown_debug` (shell/record helpers and redbug),
`markdown_test` plus the two external comparison apps, `markdown_bench`,
`markdown_ex_doc` (an Elixir ExDoc fork with frontend assets), the Python
`codegen` pipeline, and the vendored Erlang.mk. The parser never depends on them.

## Proposed public API

| Module | Role |
| --- | --- |
| `markdown` | `parse/1,2`, `to_html/1`, `to_html_with_options/2`, `to_mdast/2` |
| `markdown_options` | Combined options: `default/0,1`, `commonmark/0,1`, `gfm/0,1`, `mdx/0,1`, `new/1,2`, `put/3,4`, `cast_*` |
| `markdown_parse_options`, `markdown_compile_options`, `markdown_construct_options` | The parse, HTML-compile and construct-flag parts of the options |
| `markdown_mdast_node` and the `markdown_mdast_*` records | The Mdast tree returned by `to_mdast/2`, with unist positions |
| `markdown_message` | Error value for MDX syntax errors |
| `markdown_extension` (behaviour), `markdown_extension_parser`, `markdown_extension_html`, `markdown_extension_mdast`, `markdown_extension_registry` | Extension API; `markdown_ial` is the built-in kramdown-style attribute-list extension |

Input is a UTF-8 binary. Results are `{ok, Value} | {error, Message}`; markdown
itself has no syntax errors, so `{error, _}` arises only from enabled MDX
constructs. Every `/1` preset accepts a map or keyword list of overrides, for
example `markdown_options:gfm(#{compile => #{allow_dangerous_html => true}})`.
See [README.md](README.md) for usage and the extension behaviour.

All other modules are implementation detail: the tokenizer and state machine,
constructs, resolvers, subtokenizer, event and vector types, and utilities. They
are exported today only because they call each other across modules, and none
uses `-moduledoc false` yet. The `{some, X} | none` options, `markdown_vec` and
`usize()` aliases come from the port's source algorithms. They are visible through
`parse/1,2` and in Mdast records, whose `children` are `markdown_vec` values and
whose `position` is an option.

### Removed or moved exports

- Commit `0bc96e6` removed 383 exported `markdown_state:<StateName>/1` wrappers.
  They only forwarded to construct functions and had no callers elsewhere in the
  repository. Callers migrate to the retained dispatcher with the same state
  names, for example `markdown_state:attention_inside(Tokenizer)` becomes
  `markdown_state:call(Tokenizer, attention_inside)`. Downstream use outside this
  repository cannot be ruled out, so treat this as a breaking change to an
  internal surface.
- Commit `5279757` moved the former `markdown` shell helpers (`test/*`,
  `mdast/*`, `doc/0`, `pretty_format/1`, `pretty_print/1`, `record_defs/0`,
  `record_print_fun/*`, `display/3`, counter/stack helpers) and the
  `markdown_debug`, `markdown_debug_types` and `markdown_formatter` modules into
  the optional `markdown_debug` application. The parser entry points kept their
  signatures and behaviour.
- Commit `14a272d` added the exported type `markdown_types:lossy_chardata/0`. The
  lossy Unicode helpers and `markdown_types:unicode_next/1` now declare the
  out-of-range code points they already replaced or reported. No compiled code
  changed.

## Dialects and options

| Preset | Constructs |
| --- | --- |
| `default` = `commonmark` | CommonMark 0.31.2: attention, autolinks, block quotes, character escapes and references, indented/fenced/text code, definitions, hard breaks, ATX/setext headings, HTML flow/text, images, links, list items, thematic breaks |
| `gfm` | CommonMark plus GFM autolink literals, footnotes, strikethrough, tables and task-list items; HTML compilation also enables `gfm_tagfilter` |
| `mdx` | CommonMark without autolinks, indented code and raw HTML; adds MDX ESM, expressions and JSX |

Opt-in construct flags, off in every preset: `frontmatter`, `math_flow`,
`math_text`, `attribute_list_flow` and `attribute_list_text` (normally enabled
through the `markdown_ial` extension). Parse options add
`gfm_strikethrough_single_tilde`, `math_text_single_dollar` and the optional
`mdx_expression_parse` and `mdx_esm_parse` callbacks. Without those callbacks,
embedded JavaScript is delimited but not parsed.

HTML output is safe by default. Raw HTML is escaped unless
`allow_dangerous_html` is set. Unsafe protocols in link and image URLs become
empty URLs unless `allow_dangerous_protocol` is set, and `allow_any_img_src`
permits any image source. Other compile options are `default_line_ending`, the
`gfm_footnote_*` labels and clobber prefix, `gfm_task_list_item_checkable`,
`gfm_tagfilter` and `extensions`.

## Source and license provenance

- Repository code is Apache-2.0 ([LICENSE.md](LICENSE.md)), copyright Meta
  Platforms, Inc. and WhatsApp LLC. Erlang/OTP uses the same license.
- The parser follows `markdown-rs` (MIT), which follows `micromark` (MIT). The
  construct modules cite their micromark references in markdown-rs's
  documentation style. Constant comments and test messages such as
  `wooorm/markdown-rs#11` carry over from markdown-rs. The repository has no
  third-party notice for this derived material.
- `codegen/commonmark-spec.txt` is CommonMark 0.31.2 by John MacFarlane
  (CC BY-SA 4.0). Generated test suites contain its examples.
- `codegen/UnicodeData.txt` and `DerivedCoreProperties.txt` are Unicode 17.0.0
  data (Unicode License v3). Seven generated core files, including
  `markdown_util_unicode`, are produced from the codegen inputs and carry
  `@generated SignedSource` headers.
- `markdown_util_character_reference` cites `wooorm/decode-named-character-reference`
  for its named-reference table in `markdown_const.hrl`.
- Tests compare against Pandoc 3.12 (GPL-2.0-or-later) and markdown-rs 1.0.0 as
  external executables only. Neither is linked or shipped with the library.
- `markdown_ex_doc` is based on `elixir-lang/ex_doc` at
  `281d449e820e8b46aa30c18a91ad49073599fb97` (Apache-2.0); see
  [UPSTREAM.md](apps/markdown_ex_doc/UPSTREAM.md).

## Compatibility

Toolchain: Erlang/OTP 29.1.1, rebar3 3.27.1, ELP 2026-10-05 (OTP 29.0 build,
standalone), erlfmt 1.8.0, PropEr 1.5.0, redbug 2.1.0, rebar3_proper 0.12.1,
Elixir/Mix 1.20.4, Pandoc 3.12, Rust/Cargo 1.99.0 with markdown-rs 1.0.0
(`unicode-id` 0.3.7), Python 3.14.8, Poetry 2.5.1, Just 1.58.0, Node 26.10.0
and npm 12.2.0. `eqwalizer_support` is pinned at
`01f151ca206bb019db0999a2c9c8c8aaae79bbab`, and Erlang.mk is generated from
`beafddd3f722d8cacf857e0fed205e66d8a7a064`.

Some pins are deliberately not the latest release:
- **ESLint and plugins (ExDoc frontend):** ESLint 8.57.1, eslint-plugin-n 16.6.2
  and eslint-plugin-promise 6.6.0. The latest Standard, 17.1.0, still declares peer
  ranges for ESLint 8, plugin-n 15/16 and plugin-promise 6; resolving the newest
  peers produced peer-override warnings.
- **`eqwalizer_support`:** pinned to a commit because its release tags predate the
  support code in use.
- **CommonMark 0.31.2 and Unicode 17.0.0 inputs:** kept, because changing them
  changes parser behaviour.

| Command | Exit | Result | Revision |
| --- | ---: | --- | --- |
| `rebar3 compile`, `rebar3 xref` | 0 | 162 production modules | `1b43ace` |
| `rebar3 dialyzer` | 0 | no warnings | `1b43ace` |
| `make erlfmt-check` | 0 | formatted; checks without rewriting | `1b43ace` |
| `make eqwalizer` | 0 | full test,analysis project, 698 seconds | `1b43ace` |
| `rebar3 ct` with real Pandoc and markdown-rs | 1 | 2,634 executed: 2,631 passed, 3 failed, 0 skipped | `1b43ace` |
| `rebar3 as test dialyzer` | 1 | 179 warnings, all in test code; see below | `1b43ace` |
| `mix compile --warnings-as-errors`, `mix test` (ExDoc) | 0 | 97 tests passed | `1b43ace` |
| frontend `npm test`, lint and build | 0 | 19 tests passed | `913ee4a`; assets unchanged since |

The three CT failures are the Pandoc smoke, property and stateful comparisons.
Pandoc omits the final newline inside fenced code. This library and markdown-rs
both emit `<pre><code>code\n</code></pre>`, as the CommonMark reference output
does. The comparator preserves meaningful whitespace, so the difference stays
visible instead of being normalized away. Both markdown-rs comparisons pass.

The 179 remaining test-profile Dialyzer warnings are deliberate negative tests or
tool artifacts:
- 174 come from asserting that the 174-atom event-name guard macro rejects a
  literal binary name;
- 3 come from funs that pass invalid code points to the strict Unicode helpers
  and assert `badarg`;
- 1 is a runtime `?assertMatch` that the types already prove;
- 1 is `cthr:pal/2`, which rebar3's `cth_readable` transform substitutes for
  `ct:pal/2`.

Core modules have none.

## Size and performance

Core is every tracked `.erl` and `.hrl` file under `apps/markdown/src` and
`apps/markdown/include`, including generated code, comments and docs. Measured at
`1b43ace` against `d00463d`: 179 → 175 files, 75,146 → 71,217 lines, and
2,826,646 → 2,664,393 bytes. Most of the reduction comes from the debug split and
the direct state dispatch.

Direct dispatch was measured on 10,524 OTP 29 documentation entries
(5,108,484 bytes) against `4173c26`: two interleaved sets of seven fresh-process
rounds each. Elapsed time fell 4.94–5.00% for default HTML and 3.36–3.55% for GFM
HTML. The ExDoc Mdast reduction (2.48% and 3.21%) does not exceed repeat
variation. All 31,572 output digests (three modes) match the `bd08686` reference
outputs, with no crashes; `d00463d` crashes in 2 default-HTML, 2 GFM-HTML and 3
Mdast cases there.

## Remaining blockers for upstream review

1. **Provenance and licensing review.** Add notices for the MIT-derived
   markdown-rs/micromark material and decide whether the CC BY-SA CommonMark
   examples and Unicode data may ship with OTP tests and generated code.
2. **Public surface.** Choose the supported modules, hide the rest with
   `-moduledoc false`, and decide whether option tuples, `markdown_vec` and
   extension hook contexts are acceptable as long-term OTP types.
3. **Scope.** Decide whether MDX (ESM, expressions, JSX), math, frontmatter and
   the extension API belong in OTP, or only CommonMark and GFM.
4. **Repository conventions.** All 162 modules carry `-oncall("whatsapp_clr")`.
   Generated files carry SignedSource headers, and the `.app` file mentions a
   BUCK file. Regenerating requires the Python codegen image rather than OTP's
   build.
5. **Test oracles and analysis policy.** The three Pandoc failures need an
   agreed expected-difference policy, and the 179 test-only Dialyzer warnings
   need restructuring or acceptance in OTP's CI.
6. **Performance evidence.** HTML gains are modest and the full ExDoc Mdast gain
   is unestablished; no claim beyond the measurements above is made.
