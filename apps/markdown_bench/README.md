# markdown_bench

`markdown_bench` is a small benchmark app for measuring the parser and renderer
with stable fixture inputs.

Run the default README-sized benchmark from the repository root:

```sh
make bench
```

The command writes an Erlang term artifact to
`_build/bench/markdown_bench/results.term`. Override the output path with
`BENCH_OUTPUT=/path/to/results.term make bench`.

Runtime knobs:

- `MARKDOWN_BENCH_INPUT`: input Markdown file, default `README.md`
- `MARKDOWN_BENCH_ITERATIONS`: measured samples per case, default `31`
- `MARKDOWN_BENCH_WARMUP`: warmup runs per case, default `3`

The artifact includes per-case median and p99 wall time, reductions, process
memory, heap, and garbage-collection counters.
