%%%-----------------------------------------------------------------------------
%%% %CopyrightBegin%
%%%
%%% SPDX-License-Identifier: Apache-2.0
%%%
%%% Copyright (c) Meta Platforms, Inc. and affiliates.
%%% Copyright (c) WhatsApp LLC
%%%
%%% Licensed under the Apache License, Version 2.0 (the "License");
%%% you may not use this file except in compliance with the License.
%%% You may obtain a copy of the License at
%%%
%%%     http://www.apache.org/licenses/LICENSE-2.0
%%%
%%% Unless required by applicable law or agreed to in writing, software
%%% distributed under the License is distributed on an "AS IS" BASIS,
%%% WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
%%% See the License for the specific language governing permissions and
%%% limitations under the License.
%%%
%%% %CopyrightEnd%
%%%-----------------------------------------------------------------------------
%%% % @format
-module(markdown_bench).
-moduledoc """
Benchmark entry point for Markdown parser and renderer cases.

`markdown_bench` runs a small set of real and synthetic Markdown inputs through
parser, HTML renderer, mdast compiler, and mdast term serialization cases.  The
result is written as an Erlang term text artifact:
`{markdown_bench_result, Metadata}`.

## Entry points

Use `run/0` to run the default fixture registry and write to the configured
artifact path, `run/1` to choose only the artifact path, or `run/2` to run a
single input file and choose the artifact path.

## Environment

The default fixture registry can be adjusted without changing code:

* `MARKDOWN_BENCH_OUTPUT` sets the artifact path for `run/0`.
* `MARKDOWN_BENCH_INPUT` replaces the registry with one custom file fixture.
* `MARKDOWN_BENCH_SUITE` selects `all`, `real`, or `synthetic` fixtures when
  `MARKDOWN_BENCH_INPUT` is unset.
* `MARKDOWN_BENCH_ITERATIONS` sets the measured sample count.
* `MARKDOWN_BENCH_WARMUP` sets the unmeasured warmup count before sampling.

Malformed or non-positive iteration and warmup values fall back to the defaults.

## Artifact metrics

The artifact includes OTP/runtime metadata, input metadata, iteration counts,
and per-case summaries.  Each case reports `min`, `median`, `p99`, and `max` for
elapsed microseconds, reductions, process memory after the run, memory delta,
total heap size after the run, garbage collection count, and reclaimed garbage
collection words.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

%% API
-export([
    run/0,
    run/1,
    run/2
]).

%% Types
-type bench_case() :: #{
    name := atom(),
    input := atom(),
    operation := operation(),
    input_bytes := non_neg_integer(),
    run := fun(() -> non_neg_integer())
}.
-type operation() :: parse | parse_html | mdast_compile | mdast_term_to_binary.
-type fixture() :: #{
    name := atom(),
    bytes := binary(),
    source := map()
}.
-type metric_summary() :: #{
    min := integer(),
    median := integer(),
    p99 := integer(),
    max := integer()
}.
-type sample() :: #{atom() => integer()}.

%% Macros
-define(DEFAULT_INPUT, "README.md").
-define(DEFAULT_OUTPUT, "_build/bench/markdown_bench/results.term").
-define(DEFAULT_ITERATIONS, 31).
-define(DEFAULT_WARMUP, 3).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Run the default benchmark registry and write an artifact to the configured path.

`MARKDOWN_BENCH_OUTPUT` controls the output path and defaults to
`_build/bench/markdown_bench/results.term`.  `MARKDOWN_BENCH_INPUT` can replace
the registry with a single file fixture; otherwise `MARKDOWN_BENCH_SUITE`
selects `all`, `real`, or `synthetic` fixtures.
""".
-spec run() -> ok.
run() ->
    run(default_output_path()).

-doc """
Run the default benchmark registry and write an artifact to `OutputPath`.

This entry point ignores `MARKDOWN_BENCH_OUTPUT` because the output path is
provided explicitly.  Fixture selection still follows `MARKDOWN_BENCH_INPUT`
and `MARKDOWN_BENCH_SUITE`.
""".
-spec run(OutputPath) -> ok when OutputPath :: file:filename_all().
run(OutputPath) ->
    run_with_fixtures(fixture_registry(), OutputPath).

-doc """
Run benchmark cases for one input file and write an artifact to `OutputPath`.

The input is recorded as the `custom` fixture.  Iteration and warmup counts still
come from `MARKDOWN_BENCH_ITERATIONS` and `MARKDOWN_BENCH_WARMUP` when those
environment variables contain positive integers.
""".
-spec run(InputPath, OutputPath) -> ok when InputPath :: file:filename_all(), OutputPath :: file:filename_all().
run(InputPath, OutputPath) ->
    run_with_fixtures([read_file_fixture(custom, InputPath)], OutputPath).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec run_with_fixtures(Fixtures, OutputPath) -> ok when
    Fixtures :: [fixture()], OutputPath :: file:filename_all().
run_with_fixtures(Fixtures, OutputPath) ->
    run_with_fixtures(
        Fixtures,
        OutputPath,
        env_pos_integer("MARKDOWN_BENCH_ITERATIONS", ?DEFAULT_ITERATIONS),
        env_pos_integer("MARKDOWN_BENCH_WARMUP", ?DEFAULT_WARMUP)
    ).

-spec run_with_fixtures(Fixtures, OutputPath, Iterations, Warmup) -> ok when
    Fixtures :: [fixture()],
    OutputPath :: file:filename_all(),
    Iterations :: pos_integer(),
    Warmup :: non_neg_integer().
run_with_fixtures(Fixtures, OutputPath, Iterations, Warmup) ->
    Results = run_fixture_cases(Fixtures, Iterations, Warmup),
    Artifact = artifact(Fixtures, Iterations, Warmup, Results),
    ok = write_artifact(OutputPath, Artifact),
    io:format("wrote benchmark artifact: ~ts~n", [OutputPath]),
    ok.

-spec default_output_path() -> file:filename_all().
default_output_path() ->
    env_path("MARKDOWN_BENCH_OUTPUT", ?DEFAULT_OUTPUT).

-spec env_path(Name, Default) -> file:filename_all() when Name :: string(), Default :: file:filename_all().
env_path(Name, Default) ->
    case os:getenv(Name) of
        false -> Default;
        Path -> Path
    end.

-spec env_pos_integer(Name, Default) -> pos_integer() when Name :: string(), Default :: pos_integer().
env_pos_integer(Name, Default) ->
    case os:getenv(Name) of
        false -> Default;
        Value -> parse_pos_integer(Value, Default)
    end.

-spec parse_pos_integer(Value, Default) -> pos_integer() when Value :: string(), Default :: pos_integer().
parse_pos_integer(Value, Default) ->
    case string:to_integer(Value) of
        {Integer, []} when Integer > 0 -> Integer;
        _ -> Default
    end.

-spec fixture_registry() -> [fixture()].
fixture_registry() ->
    case os:getenv("MARKDOWN_BENCH_INPUT") of
        false ->
            default_fixture_registry();
        InputPath ->
            [read_file_fixture(custom, InputPath)]
    end.

-spec default_fixture_registry() -> [fixture()].
default_fixture_registry() ->
    case os:getenv("MARKDOWN_BENCH_SUITE") of
        false -> all_fixtures();
        "all" -> all_fixtures();
        "real" -> real_fixtures();
        "synthetic" -> synthetic_fixtures();
        _Other -> all_fixtures()
    end.

-spec all_fixtures() -> [fixture()].
all_fixtures() ->
    real_fixtures() ++ synthetic_fixtures().

-spec real_fixtures() -> [fixture()].
real_fixtures() ->
    [
        read_file_fixture(readme, ?DEFAULT_INPUT),
        read_file_fixture(commonmark_spec, "codegen/commonmark-spec.txt")
    ].

-spec read_file_fixture(Name, InputPath) -> fixture() when Name :: atom(), InputPath :: file:filename_all().
read_file_fixture(Name, InputPath) ->
    InputAbsPath = filename:absname(InputPath),
    {ok, InputBytes} = file:read_file(InputAbsPath),
    #{
        name => Name,
        bytes => InputBytes,
        source => #{
            kind => file,
            path => path_to_binary(InputAbsPath)
        }
    }.

-spec synthetic_fixtures() -> [fixture()].
synthetic_fixtures() ->
    [
        synthetic_fixture(deep_list, deep_list_fixture(160), <<"160 nested unordered list items">>),
        synthetic_fixture(
            long_line_emphasis, long_line_emphasis_fixture(2048), <<"Long single paragraph with many delimiter runs">>
        ),
        synthetic_fixture(code_fence_heavy, code_fence_heavy_fixture(256, 4), <<"Many fenced Erlang code blocks">>),
        synthetic_fixture(table_grid, table_grid_fixture(160, 16), <<"Large pipe-table-shaped grid">>),
        synthetic_fixture(ial_stress, ial_stress_fixture(256), <<"Many Earmark-style IAL-decorated blocks">>)
    ].

-spec synthetic_fixture(Name, InputBytes, Description) -> fixture() when
    Name :: atom(), InputBytes :: binary(), Description :: binary().
synthetic_fixture(Name, InputBytes, Description) ->
    #{
        name => Name,
        bytes => InputBytes,
        source => #{
            kind => synthetic,
            generator => Name,
            description => Description
        }
    }.

-spec deep_list_fixture(Depth) -> binary() when Depth :: pos_integer().
deep_list_fixture(Depth) ->
    iolist_to_binary([deep_list_line(Index) || Index <- lists:seq(1, Depth)]).

-spec deep_list_line(Index) -> iodata() when Index :: pos_integer().
deep_list_line(Index) ->
    Indent = lists:duplicate((Index - 1) * 2, $\s),
    [Indent, "- item ", integer_to_binary(Index), $\n].

-spec long_line_emphasis_fixture(Repeats) -> binary() when Repeats :: pos_integer().
long_line_emphasis_fixture(Repeats) ->
    iolist_to_binary([
        "Paragraph ",
        lists:duplicate(Repeats, "*a_"),
        " closing markers ",
        lists:duplicate(Repeats div 4, "*_"),
        $\n
    ]).

-spec code_fence_heavy_fixture(Blocks, LinesPerBlock) -> binary() when
    Blocks :: pos_integer(), LinesPerBlock :: pos_integer().
code_fence_heavy_fixture(Blocks, LinesPerBlock) ->
    iolist_to_binary([code_fence_block(Block, LinesPerBlock) || Block <- lists:seq(1, Blocks)]).

-spec code_fence_block(Block, LinesPerBlock) -> iodata() when
    Block :: pos_integer(), LinesPerBlock :: pos_integer().
code_fence_block(Block, LinesPerBlock) ->
    [
        "```erlang\n",
        [code_fence_line(Block, Line) || Line <- lists:seq(1, LinesPerBlock)],
        "```\n\n"
    ].

-spec code_fence_line(Block, Line) -> iodata() when Block :: pos_integer(), Line :: pos_integer().
code_fence_line(Block, Line) ->
    [
        "%% block ",
        integer_to_binary(Block),
        " line ",
        integer_to_binary(Line),
        " = markdown_bench\n"
    ].

-spec table_grid_fixture(Rows, Columns) -> binary() when Rows :: pos_integer(), Columns :: pos_integer().
table_grid_fixture(Rows, Columns) ->
    iolist_to_binary([
        table_row(<<"h">>, 0, Columns),
        table_separator(Columns),
        [table_row(<<"r">>, Row, Columns) || Row <- lists:seq(1, Rows)]
    ]).

-spec table_row(Prefix, Row, Columns) -> iodata() when
    Prefix :: binary(), Row :: non_neg_integer(), Columns :: pos_integer().
table_row(Prefix, Row, Columns) ->
    [$|, [table_cell(Prefix, Row, Column) || Column <- lists:seq(1, Columns)], $\n].

-spec table_cell(Prefix, Row, Column) -> iodata() when
    Prefix :: binary(), Row :: non_neg_integer(), Column :: pos_integer().
table_cell(Prefix, Row, Column) ->
    [$\s, Prefix, integer_to_binary(Row), $_, integer_to_binary(Column), " |"].

-spec table_separator(Columns) -> iodata() when Columns :: pos_integer().
table_separator(Columns) ->
    [$|, lists:duplicate(Columns, " --- |"), $\n].

-spec ial_stress_fixture(Blocks) -> binary() when Blocks :: pos_integer().
ial_stress_fixture(Blocks) ->
    iolist_to_binary([ial_block(Block) || Block <- lists:seq(1, Blocks)]).

-spec ial_block(Block) -> iodata() when Block :: pos_integer().
ial_block(Block) ->
    BlockBin = integer_to_binary(Block),
    [
        "## Heading ",
        BlockBin,
        "\n{: #heading-",
        BlockBin,
        " .bench .stress data-index=\"",
        BlockBin,
        "\"}\n\n",
        "Paragraph with [link ",
        BlockBin,
        "](https://example.com/",
        BlockBin,
        ") and `code ",
        BlockBin,
        "`.\n",
        "{: .para data-kind=\"ial\" data-index=\"",
        BlockBin,
        "\"}\n\n"
    ].

-spec run_fixture_cases(Fixtures, Iterations, Warmup) -> Results when
    Fixtures :: [fixture()],
    Iterations :: pos_integer(),
    Warmup :: non_neg_integer(),
    Results :: [map()].
run_fixture_cases(Fixtures, Iterations, Warmup) ->
    [
        run_case(benchmark_case(Fixture, Operation), Iterations, Warmup)
     || Fixture <- Fixtures, Operation <- benchmark_operations()
    ].

-spec benchmark_operations() -> [operation()].
benchmark_operations() ->
    [parse, parse_html, mdast_compile, mdast_term_to_binary].

-spec benchmark_case(Fixture, Operation) -> bench_case() when Fixture :: fixture(), Operation :: operation().
benchmark_case(Fixture, mdast_compile) ->
    InputName = maps:get(name, Fixture),
    InputBytes = maps:get(bytes, Fixture),
    {Events, ParseState} = parse_input(InputBytes),
    Bytes = markdown_parse_state:bytes(ParseState),
    #{
        name => case_name(InputName, mdast_compile),
        input => InputName,
        operation => mdast_compile,
        input_bytes => byte_size(InputBytes),
        run => fun() -> mdast_compile_success(Events, Bytes) end
    };
benchmark_case(Fixture, mdast_term_to_binary) ->
    InputName = maps:get(name, Fixture),
    InputBytes = maps:get(bytes, Fixture),
    Node = mdast_node(InputBytes),
    #{
        name => case_name(InputName, mdast_term_to_binary),
        input => InputName,
        operation => mdast_term_to_binary,
        input_bytes => byte_size(InputBytes),
        run => fun() -> mdast_term_to_binary_bytes(Node) end
    };
benchmark_case(Fixture, Operation) ->
    InputName = maps:get(name, Fixture),
    InputBytes = maps:get(bytes, Fixture),
    #{
        name => case_name(InputName, Operation),
        input => InputName,
        operation => Operation,
        input_bytes => byte_size(InputBytes),
        run => fun() -> run_operation(Operation, InputBytes) end
    }.

-spec case_name(InputName, Operation) -> atom() when InputName :: atom(), Operation :: operation().
case_name(InputName, Operation) ->
    list_to_atom(atom_to_list(InputName) ++ "_" ++ atom_to_list(Operation)).

-spec run_operation(Operation, InputBytes) -> Result when
    Operation :: operation(), InputBytes :: binary(), Result :: non_neg_integer().
run_operation(parse, InputBytes) ->
    parse_events(InputBytes);
run_operation(parse_html, InputBytes) ->
    html_bytes(InputBytes).

-spec parse_events(InputBytes) -> EventCount when InputBytes :: binary(), EventCount :: non_neg_integer().
parse_events(InputBytes) ->
    {Events, _ParseState} = parse_input(InputBytes),
    markdown_vec:size(Events).

-spec parse_input(InputBytes) -> {Events, ParseState} when
    InputBytes :: binary(),
    Events :: markdown_vec:t(markdown_event:t()),
    ParseState :: markdown_parse_state:t().
parse_input(InputBytes) ->
    {ok, {Events, ParseState}} = markdown:parse(InputBytes),
    {Events, ParseState}.

-spec html_bytes(InputBytes) -> HtmlBytes when InputBytes :: binary(), HtmlBytes :: non_neg_integer().
html_bytes(InputBytes) ->
    {ok, Html} = markdown:to_html(InputBytes),
    byte_size(Html).

-spec mdast_compile_success(Events, Bytes) -> Result when
    Events :: markdown_vec:t(markdown_event:t()), Bytes :: binary(), Result :: non_neg_integer().
mdast_compile_success(Events, Bytes) ->
    {ok, _Node} = markdown_mdast:compile(Events, Bytes),
    1.

-spec mdast_node(InputBytes) -> Node when InputBytes :: binary(), Node :: markdown_mdast_node:t().
mdast_node(InputBytes) ->
    {Events, ParseState} = parse_input(InputBytes),
    Bytes = markdown_parse_state:bytes(ParseState),
    {ok, Node} = markdown_mdast:compile(Events, Bytes),
    Node.

-spec mdast_term_to_binary_bytes(Node) -> Bytes when Node :: markdown_mdast_node:t(), Bytes :: non_neg_integer().
mdast_term_to_binary_bytes(Node) ->
    Serialized = term_to_binary(Node),
    byte_size(Serialized).

-spec run_case(Case, Iterations, Warmup) -> Result when
    Case :: bench_case(), Iterations :: pos_integer(), Warmup :: non_neg_integer(), Result :: map().
run_case(Case, Iterations, Warmup) ->
    ok = warmup(Case, Warmup),
    Samples = run_samples(Case, Iterations),
    Summary = summarize_samples(Samples),
    Summary#{
        name => maps:get(name, Case),
        input => maps:get(input, Case),
        operation => maps:get(operation, Case),
        input_bytes => maps:get(input_bytes, Case),
        samples => length(Samples),
        result => maps:get(result, hd(Samples))
    }.

-spec warmup(Case, Count) -> ok when Case :: bench_case(), Count :: non_neg_integer().
warmup(_Case, 0) ->
    ok;
warmup(Case, Count) when Count > 0 ->
    Run = maps:get(run, Case),
    _Result = Run(),
    warmup(Case, Count - 1).

-spec run_samples(Case, Iterations) -> Samples when
    Case :: bench_case(), Iterations :: pos_integer(), Samples :: [sample()].
run_samples(Case, Iterations) ->
    [measure(Case) || _ <- lists:seq(1, Iterations)].

-spec measure(Case) -> Sample when Case :: bench_case(), Sample :: sample().
measure(Case) ->
    Run = maps:get(run, Case),
    erlang:garbage_collect(),
    MemoryBefore = process_info_integer(memory),
    TotalHeapBefore = process_info_integer(total_heap_size),
    ReductionsBefore = process_info_integer(reductions),
    {GcCountBefore, GcWordsBefore} = gc_statistics(),
    Start = erlang:monotonic_time(microsecond),
    Result = Run(),
    Stop = erlang:monotonic_time(microsecond),
    ReductionsAfter = process_info_integer(reductions),
    MemoryAfter = process_info_integer(memory),
    TotalHeapAfter = process_info_integer(total_heap_size),
    {GcCountAfter, GcWordsAfter} = gc_statistics(),
    #{
        time_microseconds => Stop - Start,
        reductions => ReductionsAfter - ReductionsBefore,
        memory_before_bytes => MemoryBefore,
        memory_after_bytes => MemoryAfter,
        memory_delta_bytes => MemoryAfter - MemoryBefore,
        total_heap_size_before_words => TotalHeapBefore,
        total_heap_size_after_words => TotalHeapAfter,
        gc_count => GcCountAfter - GcCountBefore,
        gc_words_reclaimed => GcWordsAfter - GcWordsBefore,
        result => Result
    }.

-spec process_info_integer(Item) -> Value when
    Item :: memory | total_heap_size | reductions, Value :: integer().
process_info_integer(Item) ->
    {Item, Value} = erlang:process_info(self(), Item),
    Value.

-spec gc_statistics() -> {Count, WordsReclaimed} when Count :: non_neg_integer(), WordsReclaimed :: non_neg_integer().
gc_statistics() ->
    {Count, WordsReclaimed, _Unused} = erlang:statistics(garbage_collection),
    {Count, WordsReclaimed}.

-spec summarize_samples(Samples) -> Summary when Samples :: [sample()], Summary :: map().
summarize_samples(Samples = [_ | _]) ->
    #{
        time_microseconds => summarize_sample_metric(time_microseconds, Samples),
        reductions => summarize_sample_metric(reductions, Samples),
        memory_after_bytes => summarize_sample_metric(memory_after_bytes, Samples),
        memory_delta_bytes => summarize_sample_metric(memory_delta_bytes, Samples),
        total_heap_size_after_words => summarize_sample_metric(total_heap_size_after_words, Samples),
        gc_count => summarize_sample_metric(gc_count, Samples),
        gc_words_reclaimed => summarize_sample_metric(gc_words_reclaimed, Samples)
    }.

-spec summarize_sample_metric(Key, Samples) -> Summary when
    Key :: atom(), Samples :: [sample()], Summary :: metric_summary().
summarize_sample_metric(Key, Samples) ->
    summarize_metric([maps:get(Key, Sample) || Sample <- Samples]).

-spec summarize_metric(Values) -> Summary when Values :: [integer(), ...], Summary :: metric_summary().
summarize_metric(Values) ->
    Sorted = lists:sort(Values),
    #{
        min => hd(Sorted),
        median => percentile_sorted(Sorted, 50),
        p99 => percentile_sorted(Sorted, 99),
        max => lists:last(Sorted)
    }.

-spec percentile_sorted(Sorted, Percent) -> Value when
    Sorted :: [integer(), ...], Percent :: pos_integer(), Value :: integer().
percentile_sorted(Sorted, Percent) ->
    Length = length(Sorted),
    Index = max(1, min(Length, ((Length * Percent) + 99) div 100)),
    lists:nth(Index, Sorted).

-spec artifact(Fixtures, Iterations, Warmup, Results) -> Artifact when
    Fixtures :: [fixture()],
    Iterations :: pos_integer(),
    Warmup :: non_neg_integer(),
    Results :: [map()],
    Artifact :: {markdown_bench_result, map()}.
artifact(Fixtures, Iterations, Warmup, Results) ->
    {markdown_bench_result, #{
        version => 2,
        generated_at_unix_seconds => erlang:system_time(second),
        otp_release => erlang:system_info(otp_release),
        erts_version => erlang:system_info(version),
        schedulers_online => erlang:system_info(schedulers_online),
        inputs => [fixture_metadata(Fixture) || Fixture <- Fixtures],
        iterations => Iterations,
        warmup => Warmup,
        cases => Results
    }}.

-spec fixture_metadata(Fixture) -> map() when Fixture :: fixture().
fixture_metadata(Fixture) ->
    #{
        name => maps:get(name, Fixture),
        bytes => byte_size(maps:get(bytes, Fixture)),
        source => maps:get(source, Fixture)
    }.

-spec path_to_binary(Path) -> binary() when Path :: file:filename_all().
path_to_binary(Path) ->
    case unicode:characters_to_binary(Path) of
        Binary when is_binary(Binary) -> Binary;
        {error, Encoded, _Rest} -> Encoded;
        {incomplete, Encoded, _Rest} -> Encoded
    end.

-spec write_artifact(OutputPath, Artifact) -> ok when
    OutputPath :: file:filename_all(), Artifact :: {markdown_bench_result, map()}.
write_artifact(OutputPath, Artifact) ->
    ok = filelib:ensure_dir(OutputPath),
    ok = file:write_file(OutputPath, io_lib:format("~tp.~n", [Artifact])).
