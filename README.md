# `markdown`

[![Build Status](https://github.com/WhatsApp/erlang-markdown/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/WhatsApp/erlang-markdown/actions)

See the [CONTRIBUTING](CONTRIBUTING.md) file for how to help out.

## Installation

Add `markdown` to your Rebar3 dependencies. If you are using this repository
directly, point the dependency at the Git source:

```erlang
{deps, [
    {markdown, {git, "https://github.com/WhatsApp/erlang-markdown.git", {branch, "main"}}}
]}.
```

## Usage

```erlang
{ok, Html} = markdown:to_html(<<"# Hello, world!\n">>).
```

Use `markdown_options` when parsing and compiling should share the same
configuration:

```erlang
Options = markdown_options:gfm(#{
    compile => #{allow_dangerous_html => true}
}),
{ok, Html} = markdown:to_html_with_options(Markdown, Options).
```

Use `markdown_parse_options` directly when building Mdast:

```erlang
ParseOptions = markdown_parse_options:gfm(),
{ok, Tree} = markdown:to_mdast(Markdown, ParseOptions).
```

## Extensions

Extensions are Erlang modules that implement the `markdown_extension`
behaviour. Enable them with the top-level `extensions` option when rendering
HTML:

```erlang
Options = markdown_options:default(#{
    extensions => [markdown_ial]
}),
{ok, Html} = markdown:to_html_with_options(<<"text\n{:.lead}\n">>, Options).
```

Use parse options when building Mdast:

```erlang
ParseOptions = markdown_parse_options:default(#{
    extensions => [markdown_ial]
}),
{ok, Tree} = markdown:to_mdast(<<"text\n{:.lead}\n">>, ParseOptions).
```

Each extension entry is either a module or `{Module, Options}`:

```erlang
Options = markdown_options:default(#{
    extensions => [
        markdown_ial,
        {my_markdown_extension, #{mode => strict}}
    ]
}).
```

The extension registry validates each entry once with `Module:init/1`,
preserves list order, and rejects duplicate modules. The same normalized
registry is distributed to parse and compile options when `extensions` is set
on `markdown_options`.

### Built-in IAL

`markdown_ial` enables kramdown-style inline attribute lists:

```erlang
Options = markdown_options:default(#{
    extensions => [markdown_ial]
}),
{ok, <<"<p class=\"lead\">text</p>\n">>} =
    markdown:to_html_with_options(<<"text\n{:.lead}\n">>, Options).
```

For Mdast, IAL attributes are stored on the generic node annotation map and
read through `markdown_ial:attributes/1`:

```erlang
Attributes = markdown_ial:attributes(Node).
```

The base Mdast records do not grow IAL-specific fields. Future extensions
should use their module name as the annotation key and expose typed helper
functions for their own payloads.

## Build Profiles

The default `rebar3 compile` builds only `apps/markdown`. The parser, HTML
compiler, and Mdast compiler depend only on Erlang/OTP's `kernel` and `stdlib`;
they do not fetch ExDoc, redbug, property-test libraries, or frontend assets.
The supported toolchain is Erlang/OTP 29.1.1 and Rebar3 3.27.1. The optional
ExDoc application uses Elixir/Mix 1.20.4.

Development tools are selected explicitly:

| Command | Applications or tools added to the parser build |
| --- | --- |
| `rebar3 as debug shell` | `markdown_debug`, record formatting, and redbug 2.1.0 |
| `rebar3 ct` | Shared tests, debug tools, and both external comparison suites |
| `rebar3 as test proper` | PropEr provider and the test applications |
| `make bench` | `markdown_bench` in the `bench` profile |
| `make markdown_ex_doc` / `make ex_doc` | Documentation providers in the `docs` profile |
| `rebar3 as analysis compile` | Eqwalizer support at the pinned source revision |

`make eqwalizer` uses ELP 2026-10-05's OTP 29 build in standalone mode;
`make erlfmt-check` uses erlfmt 1.8.0. Both tools install to versioned paths
under `_build/tools`, so changing a pin cannot reuse an older root-level binary.
The analysis profile pins `eqwalizer_support` at `01f151ca206bb019db0999a2c9c8c8aaae79bbab`:
its published release tags predate the support code already used here. The
vendored Erlang.mk is built from `beafddd3f722d8cacf857e0fed205e66d8a7a064`.

When changing dependency sources, validate with a fresh `REBAR_BASE_DIR`.
Rebar3 can otherwise retain a Git checkout after a dependency switches to Hex:

```sh
REBAR_BASE_DIR=_build/fresh rebar3 as test,analysis compile
```

The former `markdown` shell helpers (`test/*`, `mdast/*`, `doc/0`,
`pretty_format/1`, `pretty_print/1`, `record_defs/0`, `record_print_fun/*`,
`display/3`, and the counter/stack helpers) now live in `markdown_debug`.
The parser entry points above keep their existing signatures and behavior.
See [markdown_debug](apps/markdown_debug/README.md) for examples.

## Documentation

Run `gmake markdown_ex_doc` to generate documentation with the local
Markdown-aware ExDoc fork into `apps/markdown/doc-markdown_ex_doc`. Run
`gmake ex_doc` to generate documentation with upstream ExDoc into
`apps/markdown/doc-ex_doc`.

[OTP_CANDIDATE.md](OTP_CANDIDATE.md) states the proposed Erlang/OTP API,
dialects, provenance, compatibility results, and remaining upstream blockers.

## Property And External Comparison Tests

Run the full Common Test suite with:

```sh
rebar3 ct
```

The comparison tools were validated with Pandoc 3.12 and markdown-rs 1.0.0
(Rust/Cargo 1.99.0, locked `unicode-id` 0.3.7). Pandoc retains a known difference
at the end of fenced code: it omits the final code newline, while Erlang and
markdown-rs retain it. The three Pandoc cases expose that difference.

Focused property suites can be run directly. The MDAST round-trip properties
live in the shared markdown test app:

```sh
rebar3 ct --suite apps/markdown_test/test/markdown_mdast_basic_SUITE
```

The external comparison suites skip cleanly when their renderer executable is
not available on `PATH`. To run the pandoc comparisons, install `pandoc` and
then run:

```sh
rebar3 ct --suite apps/markdown_e2e_pandoc/test/markdown_e2e_pandoc_SUITE
```

To run the markdown-rs comparisons, build the helper executable and put it on
`PATH` before running the suite from the repository root:

```sh
cd apps/markdown_e2e_markdown_rs/priv/markdown_rs_cli
cargo build --locked --release
export PATH="$PWD/target/release:$PATH"
cd ../../../..
rebar3 ct --suite apps/markdown_e2e_markdown_rs/test/markdown_e2e_markdown_rs_SUITE
```

### Extension Behaviour

Every extension implements:

- `id/0`, returning the extension module id.
- `init/1`, validating the options map and returning `{ok, State}` or
  `{error, Reason}`.
- `constructs/1`, returning construct flags to merge into parse options.

Optional callbacks add hook surfaces:

- `parser_hooks/1` returns flow or text parser hooks built with
  `markdown_extension_parser:flow/4` and
  `markdown_extension_parser:text/4`.
- `html_hooks/1` returns HTML hooks built with
  `markdown_extension_html:enter/3` and
  `markdown_extension_html:exit/3`. It can also return link or image
  destination rewrite hooks built with
  `markdown_extension_html:link_destination/1` and
  `markdown_extension_html:image_destination/1`, link-attribute hooks built
  with `markdown_extension_html:link_attribute/1`, code-block rewrite hooks
  built with `markdown_extension_html:code_block/1`, heading rewrite hooks
  built with `markdown_extension_html:heading/1`, or final document rewrite
  hooks built with `markdown_extension_html:document/1`.
- `mdast_hooks/1` returns Mdast hooks built with
  `markdown_extension_mdast:enter/3` and
  `markdown_extension_mdast:exit/3`.

Hook callbacks receive opaque contexts. Use the helper modules instead of
depending on tokenizer, HTML compiler, or Mdast compiler records.

### Minimal Extension

This extension consumes a flow line starting with `%`, emits the extension
event `{extension, my_marker_extension, marker}`, renders escaped HTML text,
and annotates the current Mdast node under the extension module key:

```erlang
-module(my_marker_extension).
-behaviour(markdown_extension).

-export([
    constructs/1,
    html_hooks/1,
    id/0,
    init/1,
    mdast_hooks/1,
    parser_hooks/1
]).

id() ->
    ?MODULE.

init(Options) when is_map(Options) ->
    {ok, Options}.

constructs(_State) ->
    #{}.

parser_hooks(_State) ->
    [
        markdown_extension_parser:flow(
            ?MODULE,
            marker,
            <<$%>>,
            fun markdown_extension_parser:consume_line/1
        )
    ].

html_hooks(_State) ->
    [
        markdown_extension_html:exit(
            ?MODULE,
            marker,
            fun html_marker/1
        )
    ].

mdast_hooks(_State) ->
    [
        markdown_extension_mdast:exit(
            ?MODULE,
            marker,
            fun mdast_marker/1
        )
    ].

html_marker(Context) ->
    markdown_extension_html:append_text(Context, <<"extension marker">>).

mdast_marker(Context) ->
    markdown_extension_mdast:put_annotation(Context, #{seen => true}).
```

`markdown_extension_parser:consume_line/1` and
`markdown_extension_parser:consume_marker/1` cover simple marker events.
Paired delimiter extensions can use `starts_with/2`, `peek/2`, `previous/1`,
`remaining/1`, `enter/1`, `exit/1`, `is_open/1`, and `consume_bytes/2`.
HTML hooks can append escaped text with `append_text/2` or trusted output with
`append_safe_html/2`, and can read the consumed source for an exit event with
`source/1`. Link and image destination rewrite hooks can inspect the current
destination with `destination/1` and replace it with `replace_destination/2`;
the result is still sanitized by the HTML renderer. Link-attribute hooks can
inspect the rendered link destination with `destination/1`, inspect rendered
attributes with `link_attributes/1`, then replace those attributes with
`replace_link_attributes/2`. Code-block rewrite hooks can inspect `kind/1`,
`code/1`, `language/1`, `pre_attributes/1`, and `default_code_block_html/1`,
then replace the rendered block with
`replace_code_block/2`. Heading rewrite hooks can inspect `heading_rank/1`,
`heading_text/1`, `heading_content/1`, `heading_attributes/1`, and
`default_heading_html/1`, keep per-document state with `get_state/3` and
`put_state/3`, then replace the rendered heading with `replace_heading/2`.
Document rewrite hooks can inspect `document_html/1` and
`default_document_html/1`, then replace the final rendered document with
`replace_document/2`. Mdast hooks can attach extension-owned payloads with
`put_annotation/2`.

### Current Limits

- Parser hooks support flow and text content only.
- HTML and Mdast event hooks handle extension-owned events only.
- Extension event names have the form `{extension, Module, Name}`.
- Mdast extension data belongs in module-keyed wrapper annotations.
- Resolver dispatch remains core-only.

## License

`markdown` is Apache License Version 2.0 licensed, as found in the [LICENSE](LICENSE.md) file.
