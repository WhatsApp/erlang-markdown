# markdown_ex_doc

`markdown_ex_doc` is the Elixir mirror of upstream
[`elixir-lang/ex_doc`](https://github.com/elixir-lang/ex_doc) that uses the
sibling Erlang `markdown` application as its CommonMark/GFM engine. It is
the production documentation pipeline for this umbrella; nothing else
pulls a second markdown parser.

The pinned upstream snapshot we fork from is recorded in
`UPSTREAM.md`. The conversion contract between the Erlang MDAST and ExDoc's
HTML AST tuples is documented in `ADAPTER.md`.

## Toolchain

- Erlang/OTP 29.1.1.
- Elixir/Mix 1.20.4, built for OTP 29.
- Node 26.10.0 and npm 12.2.0 for frontend assets.
- No `earmark`, no `earmark_parser`. The adapter calls
  `:markdown.to_mdast/2` in the same BEAM VM.

## Build

`markdown_ex_doc` depends on the sibling Erlang `:markdown` application as a
local `manager: :rebar3` path dependency. From this directory:

```
mix compile
mix test
mix format
```

## Status

This project is a spike in progress. The adapter currently converts the
common MDAST node shapes ExDoc needs (paragraphs, headings, emphasis,
strong, code blocks, links, images, lists with task-list checkbox state,
GFM tables with alignment, strikethrough, footnote references, raw HTML
pass-through, and rewritten math). The local `rebar3 markdown_ex_doc` plugin
(`plugins/rebar3_markdown_ex_doc/`) now drives this Mix project end-to-end and
produces a doc tree under each app's `doc/` directory. The first HTML
formatter slice consumes the provider's edoc chunks, builds ExDoc-shaped
module/function/type nodes, and writes a module index plus per-module
pages using the upstream HTML shell, sidebar/search data, extras, and the
built ExDoc asset output from `formatters/html/dist`. Track the parity
scoreboard in `PARITY.md`.

See `ADAPTER.md` for the MDAST → HTML AST shape contract.

## Generating docs

From the umbrella root:

```
rebar3 markdown_ex_doc -a markdown
```

The umbrella `markdown_ex_doc` plugin compiles the project, runs `edoc` to generate
chunks, writes `docs.config`, and then shells out to
`mix markdown_ex_doc` (a thin Mix task that delegates to
`MarkdownExDoc.CLI.main/1`). The current HTML formatter writes
`apps/markdown/doc-markdown_ex_doc/index.html` plus one page per module, and the
EPUB formatter writes `apps/markdown/doc-markdown_ex_doc/markdown.epub` with the
same modules and extras.

The plugin keeps the upstream `rebar3_ex_doc` option surface (`-a`,
`-o`, `--language`, `-l`, `-f`, `-n`, plus per-app `ex_doc` config)
so the existing `apps/*/rebar.config` continues to work unchanged. It also
reads optional per-app `markdown_ex_doc` config and overlays it on top of
`ex_doc` for local-only settings.

HTML CSS and JavaScript come from the copied upstream asset tree. When files
under `assets/` change, rebuild the generated formatter assets from this
directory:

```
npm ci --prefix assets
npm run --prefix assets build
```

The fork incorporates ExDoc v0.40.4's relevant updates. Set
`{api_reference_noindex, true}` in `docs.config` to exclude the API Reference
page from search-engine indexing; other module pages remain indexable. EPUB
metadata uses a stable project/version identifier and honors `SOURCE_DATE_EPOCH`.
See `UPSTREAM.md` for the exact source and `PARITY.md` for verified behavior and
remaining differences.

## Rendering math and Mermaid

Like upstream ExDoc, the formatter renders neither math nor Mermaid
itself: TeX math is preserved as source notation (`$x$`, `$$…$$`) and a
` ```mermaid ` fence becomes `<pre><code class="mermaid">`. You enable a
runtime by injecting JavaScript through the `before_closing_head_tag`,
`before_closing_body_tag`, and `before_closing_footer_tag` `ex_doc`
options. Each accepts a `#{Format => HTML}` map or an `{Module, Function,
Args}` tuple, and the injected scripts can listen for the `exdoc:loaded`
event the bundled JS emits on every page.

For Mermaid, the simplest path is the `with_mermaid` convenience option,
which injects the Mermaid CDN and an initializer that renders every
`pre code.mermaid` block:

```erlang
{ex_doc, [
    {with_mermaid, true}
]}.
```

For KaTeX, inject the stylesheet and auto-render script via
`before_closing_head_tag`:

```erlang
{ex_doc, [
    {before_closing_head_tag, #{html =>
        "<link rel=\"stylesheet\" href=\"https://cdn.jsdelivr.net/npm/katex/dist/katex.min.css\">"
        "<script defer src=\"https://cdn.jsdelivr.net/npm/katex/dist/katex.min.js\"></script>"
        "<script defer src=\"https://cdn.jsdelivr.net/npm/katex/dist/contrib/auto-render.min.js\"></script>"
        "<script>window.addEventListener('exdoc:loaded', () => renderMathInElement(document.body, "
        "{delimiters: [{left: '$$', right: '$$', display: true}, {left: '$', right: '$', display: false}]}));</script>"
    }}
]}.
```
