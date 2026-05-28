# markdown_bench

`markdown_bench` is a small benchmark app for measuring the parser and renderer
with stable fixture inputs.

Run the default fixture registry from the repository root:

```sh
make bench
```

The default registry includes `README.md`, `codegen/commonmark-spec.txt`, and a
small set of deterministic synthetic stress fixtures. Each fixture gets parser,
parse+HTML, isolated event-vector to MDAST compile, and isolated MDAST
`term_to_binary/1` serialization rows. The command writes an Erlang term artifact to
`_build/bench/markdown_bench/results.term`. Override the output path with
`BENCH_OUTPUT=/path/to/results.term make bench`.

Runtime knobs:

- `MARKDOWN_BENCH_INPUT`: run a single custom Markdown file instead of the
  default registry
- `MARKDOWN_BENCH_SUITE`: run `all`, `real`, or `synthetic` fixture groups,
  default `all`
- `MARKDOWN_BENCH_ITERATIONS`: measured samples per case, default `31`
- `MARKDOWN_BENCH_WARMUP`: warmup runs per case, default `3`

The artifact includes per-case median and p99 wall time, reductions, process
memory, heap, and garbage-collection counters.
