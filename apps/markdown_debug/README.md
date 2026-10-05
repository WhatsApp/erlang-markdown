# markdown_debug

Optional development tools for inspecting Markdown parser records, formatting
Erlang and Rust-style traces, walking and transforming terms, and tracing calls
with redbug. This application depends on `markdown`; the parser does not depend
on it. `markdown_formatter` and the generated `markdown_debug_types` metadata
are shipped here as well.

From the repository root:

```sh
rebar3 as debug shell
```

```erlang
{ok, {Events, _State}} = markdown:parse(<<"# Hello\n">>),
markdown_debug:rust_debug(Events),
markdown_debug:pretty_print(Events).
```

The inspection helpers formerly exported by `markdown` retain their names and
arities in `markdown_debug`, including `test/0,1,2,3`, `mdast/0,2`, `doc/0`,
`pretty_format/1`, `pretty_print/1`, `record_defs/0`, `record_print_fun/0,1`,
`display/3`, `counter_get/0`, `counter_reset/0`, `stack_push/0`, and `stack_pop/0`.
They are development utilities; normal parsing uses the public `markdown` API.

Run the existing debug and formatter contracts with:

```sh
rebar3 ct --suite apps/markdown_test/test/markdown_debug_SUITE,apps/markdown_test/test/markdown_formatter_SUITE
```

`rebar3 ct` also includes these suites. Their cases and assertions are retained
alongside the parser's behavior and representation tests.
