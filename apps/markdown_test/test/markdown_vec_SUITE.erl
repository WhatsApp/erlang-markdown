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
-module(markdown_vec_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_vec.hrl").
-include_lib("stdlib/include/assert.hrl").

-behaviour(ct_suite).

%% ct_suite callbacks
-export([
    all/0,
    groups/0,
    init_per_suite/1,
    end_per_suite/1,
    init_per_group/2,
    end_per_group/2
]).

%% Test Cases
-export([
    test_vec_list_model_properties/1,
    test_vec_edge_case_contracts/1,
    test_vec_canonical_contracts/1,
    test_vec_benchmark_coverage/1
]).

%%%=============================================================================
%%% ct_suite callbacks
%%%=============================================================================

-spec all() -> markdown_test:all().
all() ->
    [
        {group, static}
    ].

-spec groups() -> markdown_test:groups().
groups() ->
    [
        {static, [parallel], [
            test_vec_list_model_properties,
            test_vec_edge_case_contracts,
            test_vec_canonical_contracts,
            test_vec_benchmark_coverage
        ]}
    ].

-spec init_per_suite(Config :: ct_suite:ct_config()) -> markdown_test:init_per_suite().
init_per_suite(Config) ->
    Config.

-spec end_per_suite(Config :: ct_suite:ct_config()) -> markdown_test:end_per_suite().
end_per_suite(_Config) ->
    ok.

-spec init_per_group(GroupName :: ct_suite:ct_groupname(), Config :: ct_suite:ct_config()) ->
    markdown_test:init_per_group().
init_per_group(_Group, Config) ->
    Config.

-spec end_per_group(GroupName :: ct_suite:ct_groupname(), Config :: ct_suite:ct_config()) ->
    markdown_test:end_per_group().
end_per_group(_Group, _Config) ->
    ok.

%%%=============================================================================
%%% Test Cases
%%%=============================================================================

-spec test_vec_list_model_properties(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_vec_list_model_properties(_Config) ->
    markdown_proper:quickcheck(markdown_vec_prop:prop_vec_list_model_contracts(), [{numtests, 150}]).

-spec test_vec_edge_case_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_vec_edge_case_contracts(_Config) ->
    Empty = markdown_vec:new(),
    ?assertEqual([], markdown_vec:to_list(Empty)),
    ?assertEqual(none, markdown_vec:first_option(Empty)),
    ?assertEqual(none, markdown_vec:last_option(Empty)),
    ?assertEqual({Empty, none}, markdown_vec:pop_option(Empty)),
    ?assertEqual([one], markdown_vec:to_list(markdown_vec:insert(Empty, 0, one))),

    Vec = markdown_vec:from_list([3, 1, 3, 2]),
    ?assertEqual([3, 9, 1, 3, 2], markdown_vec:to_list(markdown_vec:insert(Vec, 1, 9))),
    ?assertEqual([3, 1, 3, 8], markdown_vec:to_list(markdown_vec:set_last(Vec, 8))),
    ?assertEqual([3, 1, 3, 4], markdown_vec:to_list(markdown_vec:update_last(Vec, fun(Value) -> Value * 2 end))),
    ?assertEqual([1, 3, 2], markdown_vec:to_list(markdown_vec:remove_first(Vec, 3))),
    ?assertEqual([3, 1, 2], markdown_vec:to_list(markdown_vec:remove_last(Vec, 3))),
    ?assertEqual([3, 1, 3, 2], markdown_vec:to_list(markdown_vec:remove_first(Vec, 99))),
    ?assertEqual([2, 1, 3, 3], markdown_vec:to_list(markdown_vec:swap(Vec, 0, 3))),
    ?assertEqual({markdown_vec:from_list([3, 2, 3]), 1}, markdown_vec:swap_remove(Vec, 1)),
    ?assertEqual({markdown_vec:from_list([3, 1, 3]), 2}, markdown_vec:swap_remove(Vec, 3)),
    ?assertEqual({markdown_vec:new(), 5}, markdown_vec:swap_remove(markdown_vec:from_list([5]), 0)),

    Nested = markdown_vec:from_list([
        markdown_vec:from_list([1, 2]),
        markdown_vec:from_list([]),
        markdown_vec:from_list([3])
    ]),
    ?assertEqual([1, 2, 3], markdown_vec:to_list(markdown_vec:flatten(Nested))),
    ?assertEqual([1, 2, 3, 3], markdown_vec:to_list(markdown_vec:sort(Vec))),
    ?assertEqual(
        [3, 3, 2, 1],
        markdown_vec:to_list(markdown_vec:sort_by_key(Vec, fun(_Index, Item) -> -Item end))
    ),
    ?assertEqual(
        [2, 3, 1, 3],
        markdown_vec:to_list(markdown_vec:sort_by(Vec, fun(AIndex, _AItem, BIndex, _BItem) -> AIndex >= BIndex end))
    ),
    ok.

-spec test_vec_canonical_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_vec_canonical_contracts(_Config) ->
    Nested = markdown_vec:from_list([none, [], undefined]),
    DeepNested = markdown_vec:from_list([Nested, markdown_vec:new()]),
    List = [none, {some, none}, undefined, [], Nested, DeepNested],
    Extra = {inserted, markdown_vec:from_list([{some, none}, []])},
    Vec = markdown_vec:from_list(List),
    Length = length(List),

    lists:foreach(
        fun(Size) ->
            assert_canonical(lists:sublist(List, Size), markdown_vec:truncate(Vec, Size))
        end,
        lists:seq(0, Length)
    ),

    {PopVec, PopItem} = markdown_vec:pop(Vec),
    ?assertEqual(lists:last(List), PopItem),
    assert_canonical(drop_last_any(List), PopVec),

    TakeIndex = 3,
    {TakeVec, TakeItem} = markdown_vec:take(Vec, TakeIndex),
    ?assertEqual(nth0_any(List, TakeIndex), TakeItem),
    assert_canonical(remove_at_any(List, TakeIndex), TakeVec),
    assert_canonical(remove_at_any(List, TakeIndex), markdown_vec:remove(Vec, TakeIndex)),

    InsertIndex = 2,
    assert_canonical(insert_at_any(List, InsertIndex, Extra), markdown_vec:insert(Vec, InsertIndex, Extra)),

    lists:foreach(
        fun(Index) ->
            {KeepVec, DropVec} = markdown_vec:split_off(Vec, Index),
            {KeepList, DropList} = lists:split(Index, List),
            assert_canonical(KeepList, KeepVec),
            assert_canonical(DropList, DropVec)
        end,
        lists:seq(0, Length)
    ),

    {LeftList, RightList} = lists:split(3, List),
    assert_canonical(List, markdown_vec:append(markdown_vec:from_list(LeftList), markdown_vec:from_list(RightList))),
    assert_canonical(List, markdown_vec:append(markdown_vec:from_list(LeftList), RightList)),

    SwapRemoveIndex = 1,
    {SwapRemoveVec, SwapRemoveItem} = markdown_vec:swap_remove(Vec, SwapRemoveIndex),
    ?assertEqual(nth0_any(List, SwapRemoveIndex), SwapRemoveItem),
    assert_canonical(swap_remove_at_any(List, SwapRemoveIndex), SwapRemoveVec),
    ok.

-spec test_vec_benchmark_coverage(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_vec_benchmark_coverage(_Config) ->
    Size = 4096,
    List = lists:seq(1, Size),
    {PushMicros, PushVec} = timer:tc(fun() ->
        lists:foldl(fun(Item, Vec) -> markdown_vec:push(Vec, Item) end, markdown_vec:new(), List)
    end),
    ?assertEqual(Size, markdown_vec:size(PushVec)),

    {FromListMicros, FromListVec} = timer:tc(fun() -> markdown_vec:from_list(List) end),
    ?assertEqual(PushVec, FromListVec),

    {ToListMicros, List} = timer:tc(fun() -> markdown_vec:to_list(FromListVec) end),

    Indexes = benchmark_indexes(Size, 1024),
    {GetSetMicros, SetVec} = timer:tc(fun() ->
        lists:foldl(
            fun(Index, Vec) ->
                _ = markdown_vec:get(Vec, Index),
                markdown_vec:set(Vec, Index, {set, Index})
            end,
            FromListVec,
            Indexes
        )
    end),
    ?assertEqual({set, hd(Indexes)}, markdown_vec:get(SetVec, hd(Indexes))),

    {TruncateMicros, _} = timer:tc(fun() ->
        {
            markdown_vec:truncate(FromListVec, Size - 1),
            markdown_vec:truncate(FromListVec, Size div 2),
            markdown_vec:truncate(FromListVec, 1)
        }
    end),

    {AppendSplitMicros, {AppendVec, {SplitLeft, SplitRight}}} = timer:tc(fun() ->
        {Left, Right} = lists:split(Size div 2, List),
        Vec = markdown_vec:append(markdown_vec:from_list(Left), markdown_vec:from_list(Right)),
        {Vec, markdown_vec:split_off(Vec, Size div 2)}
    end),
    ?assertEqual(FromListVec, AppendVec),
    ?assertEqual(Size div 2, markdown_vec:size(SplitLeft)),
    ?assertEqual(Size div 2, markdown_vec:size(SplitRight)),

    {MiddleOpsMicros, _} = timer:tc(fun() ->
        FrontInserted = markdown_vec:insert(FromListVec, 0, front),
        MiddleInserted = markdown_vec:insert(FromListVec, Size div 2, middle),
        EndInserted = markdown_vec:insert(FromListVec, Size - 1, near_end),
        FrontRemoved = markdown_vec:remove(FromListVec, 0),
        MiddleRemoved = markdown_vec:remove(FromListVec, Size div 2),
        EndRemoved = markdown_vec:remove(FromListVec, Size - 1),
        {FrontTaken, _} = markdown_vec:take(FromListVec, 0),
        {MiddleTaken, _} = markdown_vec:take(FromListVec, Size div 2),
        {EndTaken, _} = markdown_vec:take(FromListVec, Size - 1),
        {
            FrontInserted,
            MiddleInserted,
            EndInserted,
            FrontRemoved,
            MiddleRemoved,
            EndRemoved,
            FrontTaken,
            MiddleTaken,
            EndTaken
        }
    end),

    ct:pal(
        "markdown_vec benchmark coverage: push=~b us truncate=~b us "
        "get_set=~b us from_list=~b us to_list=~b us "
        "append_split=~b us middle_ops=~b us",
        [PushMicros, TruncateMicros, GetSetMicros, FromListMicros, ToListMicros, AppendSplitMicros, MiddleOpsMicros]
    ),
    ok.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec assert_canonical(ExpectedList, Vec) -> ok when ExpectedList :: [term()], Vec :: markdown_vec:t().
assert_canonical(ExpectedList, Vec) ->
    ?assertEqual(markdown_vec:from_list(ExpectedList), Vec),
    ok.

-spec benchmark_indexes(Size, Count) -> Indexes when
    Size :: pos_integer(), Count :: non_neg_integer(), Indexes :: [non_neg_integer()].
benchmark_indexes(Size, Count) ->
    [((Index * 1103515245) + 12345) rem Size || Index <- lists:seq(0, Count - 1)].

-spec drop_last_any(List) -> List when List :: [term()].
drop_last_any(List) ->
    {Prefix, [_Last]} = lists:split(length(List) - 1, List),
    Prefix.

-spec insert_at_any(List, Index, Item) -> List when
    List :: [term()], Index :: non_neg_integer(), Item :: term().
insert_at_any(List, Index, Item) ->
    {Prefix, Suffix} = lists:split(Index, List),
    Prefix ++ [Item | Suffix].

-spec nth0_any(List, Index) -> Item when List :: [term()], Index :: non_neg_integer(), Item :: term().
nth0_any(List, Index) ->
    lists:nth(Index + 1, List).

-spec remove_at_any(List, Index) -> List when List :: [term()], Index :: non_neg_integer().
remove_at_any(List, Index) ->
    {Prefix, [_Item | Suffix]} = lists:split(Index, List),
    Prefix ++ Suffix.

-spec replace_at_any(List, Index, Item) -> List when
    List :: [term()], Index :: non_neg_integer(), Item :: term().
replace_at_any(List, Index, Item) ->
    {Prefix, [_OldItem | Suffix]} = lists:split(Index, List),
    Prefix ++ [Item | Suffix].

-spec swap_remove_at_any(List, Index) -> List when List :: [term()], Index :: non_neg_integer().
swap_remove_at_any(List, Index) ->
    LastIndex = length(List) - 1,
    case Index of
        LastIndex ->
            drop_last_any(List);
        _ ->
            replace_at_any(drop_last_any(List), Index, lists:last(List))
    end.
