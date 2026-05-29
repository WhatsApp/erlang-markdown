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
-module(markdown_vec_bench).
-moduledoc """
Tiny local benchmark harness for vector-like modules.

This module compares Erlang implementations of the vector operations that the
parser uses in place of Rust's standard `Vec`. It does not mirror a
`markdown-rs` benchmark file: the Rust benchmark measures parser throughput with
Criterion, while this harness is a local diagnostic for choosing and checking
Erlang vector implementations.

Benchmark modules are expected to implement the `markdown_vec`-style callbacks
used here: `new/0`, `from_list/1`, `to_list/1`, `push/2`, `get/2`, `set/3`,
`pop/1`, `truncate/2`, `append/2`, `split_off/2`, `insert/3`, `remove/2`, and
`take/2`. Operations that would mutate a Rust vector return the updated Erlang
vector instead.

The exported runners print CSV rows with best-of-three `timer:tc/1` timings in
microseconds. The numbers are useful as local smoke and performance signals, not
as stable assertions for correctness.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-29"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

%% API
-export([
    run/0,
    run/1,
    run/2,
    run_module/1,
    run_module/2
]).

%% Types
-type benchmark_module() :: module().
-type measurement() :: {atom(), non_neg_integer()}.

%% Macros
-define(DEFAULT_MODULES, [markdown_vec, markdown_list_vec]).
-define(DEFAULT_SIZE, 20000).
-define(DEFAULT_RANDOM_COUNT, 4000).
-define(REPEATS, 3).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Run the default vector module benchmarks at the default size and print CSV rows
to standard output.
""".
-spec run() -> ok.
run() ->
    run(?DEFAULT_MODULES, ?DEFAULT_SIZE).

-doc """
Run benchmark measurements for either the default modules at `Size` elements or
the supplied list of vector-like `Modules` at the default size.

Each module must provide the `markdown_vec`-style callbacks documented in this
module. Results are printed as `module,operation,microseconds` CSV rows.
""".
-spec run(Size | Modules) -> ok when Size :: pos_integer(), Modules :: [benchmark_module()].
run(Size) when is_integer(Size) andalso Size > 0 ->
    run(?DEFAULT_MODULES, Size);
run(Modules) when is_list(Modules) ->
    run(Modules, ?DEFAULT_SIZE).

-doc """
Run benchmark measurements for `Modules` at `Size` elements and print CSV rows to
standard output.

The harness builds a test vector from `lists:seq(1, Size)`, runs each supported
operation, and reports the best of three microsecond timings.
""".
-spec run(Modules, Size) -> ok when Modules :: [benchmark_module()], Size :: pos_integer().
run(Modules, Size) when is_list(Modules) andalso is_integer(Size) andalso Size > 0 ->
    io:format("module,operation,microseconds~n", []),
    lists:foreach(
        fun(Module) ->
            lists:foreach(
                fun({Name, Micros}) ->
                    io:format("~ts,~ts,~b~n", [atom_to_list(Module), atom_to_list(Name), Micros])
                end,
                run_module(Module, Size)
            )
        end,
        Modules
    ),
    ok.

-doc """
Measure one vector-like module at the default size and return operation timings.
""".
-spec run_module(Module) -> [measurement()] when Module :: benchmark_module().
run_module(Module) when is_atom(Module) ->
    run_module(Module, ?DEFAULT_SIZE).

-doc """
Measure one vector-like module at `Size` elements and return `{Operation,
Microseconds}` pairs.

The module is called through the same callback surface as `markdown_vec`; missing
or incompatible callbacks fail normally so benchmark coverage stays explicit.
""".
-spec run_module(Module, Size) -> [measurement()] when Module :: benchmark_module(), Size :: pos_integer().
run_module(Module, Size) when is_atom(Module) andalso is_integer(Size) andalso Size > 0 ->
    RandomCount = min_int(?DEFAULT_RANDOM_COUNT, Size),
    List = lists:seq(1, Size),
    Vec = Module:from_list(List),
    Indexes = benchmark_indexes(Size, RandomCount),
    [
        {push, bench(fun() -> lists:foldl(fun(Item, Acc) -> Module:push(Acc, Item) end, Module:new(), List) end)},
        {from_list, bench(fun() -> Module:from_list(List) end)},
        {to_list, bench(fun() -> Module:to_list(Vec) end)},
        {random_get, bench(fun() -> lists:foldl(fun(Index, Acc) -> Acc + Module:get(Vec, Index) end, 0, Indexes) end)},
        {random_set,
            bench(fun() ->
                lists:foldl(fun(Index, Acc) -> Module:set(Acc, Index, Index) end, Vec, Indexes)
            end)},
        {pop_100,
            bench(fun() ->
                lists:foldl(fun(_, Acc) -> element(1, Module:pop(Acc)) end, Vec, lists:seq(1, min_int(100, Size)))
            end)},
        {truncate_drop1_x1000,
            bench(fun() ->
                lists:foreach(fun(_) -> Module:truncate(Vec, Size - 1) end, lists:seq(1, 1000))
            end)},
        {truncate_half_x200,
            bench(fun() ->
                lists:foreach(fun(_) -> Module:truncate(Vec, Size div 2) end, lists:seq(1, 200))
            end)},
        {truncate_one_x200,
            bench(fun() ->
                lists:foreach(fun(_) -> Module:truncate(Vec, 1) end, lists:seq(1, 200))
            end)},
        {append_split_100,
            bench(fun() ->
                {Left, Right} = lists:split(Size div 2, List),
                LeftVec = Module:from_list(Left),
                RightVec = Module:from_list(Right),
                lists:foreach(
                    fun(_) ->
                        Appended = Module:append(LeftVec, RightVec),
                        Module:split_off(Appended, Size div 2)
                    end,
                    lists:seq(1, 100)
                )
            end)},
        {insert_front_20,
            bench(fun() ->
                lists:foreach(fun(_) -> Module:insert(Vec, 0, x) end, lists:seq(1, 20))
            end)},
        {insert_mid_20,
            bench(fun() ->
                lists:foreach(fun(_) -> Module:insert(Vec, Size div 2, x) end, lists:seq(1, 20))
            end)},
        {insert_end_20,
            bench(fun() ->
                lists:foreach(fun(_) -> Module:insert(Vec, Size - 1, x) end, lists:seq(1, 20))
            end)},
        {remove_front_20,
            bench(fun() ->
                lists:foreach(fun(_) -> Module:remove(Vec, 0) end, lists:seq(1, 20))
            end)},
        {remove_mid_20,
            bench(fun() ->
                lists:foreach(fun(_) -> Module:remove(Vec, Size div 2) end, lists:seq(1, 20))
            end)},
        {remove_end_20,
            bench(fun() ->
                lists:foreach(fun(_) -> Module:remove(Vec, Size - 1) end, lists:seq(1, 20))
            end)},
        {take_front_20,
            bench(fun() ->
                lists:foreach(fun(_) -> Module:take(Vec, 0) end, lists:seq(1, 20))
            end)},
        {take_mid_20,
            bench(fun() ->
                lists:foreach(fun(_) -> Module:take(Vec, Size div 2) end, lists:seq(1, 20))
            end)},
        {take_end_20,
            bench(fun() ->
                lists:foreach(fun(_) -> Module:take(Vec, Size - 1) end, lists:seq(1, 20))
            end)}
    ].

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec bench(Fun) -> Micros when Fun :: fun(() -> dynamic()), Micros :: non_neg_integer().
bench(Fun) when is_function(Fun, 0) ->
    lists:min([
        begin
            erlang:garbage_collect(),
            {Micros, _Result} = timer:tc(Fun),
            Micros
        end
     || _ <- lists:seq(1, ?REPEATS)
    ]).

-spec benchmark_indexes(Size, Count) -> Indexes when
    Size :: pos_integer(), Count :: non_neg_integer(), Indexes :: [non_neg_integer()].
benchmark_indexes(Size, Count) ->
    [((Index * 1103515245) + 12345) rem Size || Index <- lists:seq(0, Count - 1)].

-spec min_int(A, B) -> Min when A :: integer(), B :: integer(), Min :: integer().
min_int(A, B) when A =< B ->
    A;
min_int(_A, B) ->
    B.
