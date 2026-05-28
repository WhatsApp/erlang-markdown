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

- Erlang/OTP 28.
- Elixir 1.19 paired with OTP 28 (the version that ships with Erlang/OTP 28).
- No `earmark`, no `earmark_parser`. The adapter calls
  `:markdown.to_mdast/2` in the same BEAM VM.

## Build

The umbrella owns the Erlang code paths. `mix test` prepends
`_build/default/lib/*/ebin` so calls into `:markdown` resolve at runtime; if
those beams are not present yet, it first runs `rebar3 compile` at the
umbrella root. From this directory:

```
mix compile
mix test
mix format
```

A direct `{:markdown, path: "../markdown"}` Mix dependency is intentionally
not used: Mix evaluates the sibling `rebar.config.script` without rebar3
helper modules loaded, which then attempts to fetch test-only dependencies
and fails. Compiling through rebar3 sidesteps that path.

## Status

This project is a spike in progress. The adapter currently converts the
common MDAST node shapes ExDoc needs (paragraphs, headings, emphasis,
strong, code blocks, links, images, lists with task-list checkbox state,
GFM tables with alignment, strikethrough, footnote references, raw HTML
pass-through, and rewritten math). The local `rebar3 ex_doc` plugin
(`plugins/rebar3_ex_doc/`) now drives this Mix project end-to-end and
produces a doc tree under each app's `doc/` directory. The first HTML
formatter slice consumes the provider's edoc chunks, builds ExDoc-shaped
module/function/type nodes, and writes a module index plus per-module
pages. Assets, sidebar/search, extras, ePub, and full upstream templates
are still pending. Track the parity scoreboard in `PARITY.md` once it
exists.

See `ADAPTER.md` for the MDAST → HTML AST shape contract.

## Generating docs

From the umbrella root:

```
rebar3 ex_doc -a markdown
```

The umbrella plugin compiles the project, runs `edoc` to generate
chunks, writes `docs.config`, and then shells out to
`mix markdown_ex_doc` (a thin Mix task that delegates to
`MarkdownExDoc.CLI.main/1`). The current HTML formatter writes
`apps/markdown/doc/index.html` plus one page per module. The ePub
formatter is still a placeholder `stub.epub` and will be replaced in a
follow-up slice.

The plugin keeps the upstream `rebar3_ex_doc` option surface (`-a`,
`-o`, `--language`, `-l`, `-f`, `-n`, plus per-app `ex_doc` config)
so the existing `apps/*/rebar.config` continues to work unchanged.
