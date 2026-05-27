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
-include_lib("proper/include/proper.hrl").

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

-type int_list() :: [integer()].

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
    ?assertEqual(
        true,
        proper:quickcheck(
            prop_vec_list_model_contracts(),
            [{numtests, 150}, {to_file, user}]
        )
    ),
    ok.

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
        "markdown_vec benchmark coverage: push=~b us truncate=~b us get_set=~b us from_list=~b us to_list=~b us append_split=~b us middle_ops=~b us",
        [PushMicros, TruncateMicros, GetSetMicros, FromListMicros, ToListMicros, AppendSplitMicros, MiddleOpsMicros]
    ),
    ok.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec prop_vec_list_model_contracts() -> proper:outer_test().
prop_vec_list_model_contracts() ->
    ?FORALL(
        {Left, Right, Extra},
        {bounded_integer_list(), bounded_integer_list(), range(-20, 20)},
        vec_list_model_contracts(Left, Right, Extra)
    ).

-spec bounded_integer_list() -> proper_types:type().
bounded_integer_list() ->
    resize(20, list(range(-20, 20))).

-spec vec_list_model_contracts(LeftValue, RightValue, ExtraValue) -> boolean() when
    LeftValue :: term(), RightValue :: term(), ExtraValue :: term().
vec_list_model_contracts(LeftValue, RightValue, ExtraValue) ->
    case {integer_list_option(LeftValue), integer_list_option(RightValue), integer_option(ExtraValue)} of
        {{some, Left}, {some, Right}, {some, Extra}} ->
            vec_roundtrip_contracts(Left) andalso
                vec_append_contracts(Left, Right) andalso
                vec_push_map_reverse_contracts(Left, Extra) andalso
                vec_option_contracts(Left) andalso
                vec_indexed_contracts(Left, Extra) andalso
                vec_split_truncate_contracts(Left) andalso
                vec_iterator_reduce_contracts(Left);
        _ ->
            false
    end.

-spec vec_roundtrip_contracts(List) -> boolean() when List :: int_list().
vec_roundtrip_contracts(List) ->
    Vec = markdown_vec:from_list(List),
    markdown_vec:to_list(Vec) =:= List andalso
        markdown_vec:to_list(markdown_vec:from(List)) =:= List andalso
        markdown_vec:to_list(markdown_vec:from(Vec)) =:= List andalso
        markdown_vec:to_list(markdown_vec:from(markdown_vec:iterator(Vec))) =:= List andalso
        markdown_vec:to_list(markdown_vec:from_iterator(markdown_vec:iterator(Vec, reversed))) =:= lists:reverse(List) andalso
        markdown_vec:size(Vec) =:= length(List) andalso
        markdown_vec:is_empty(Vec) =:= (List =:= []) andalso
        markdown_vec:contains(Vec, absent_marker) =:= false andalso
        lists:all(fun(Item) -> markdown_vec:contains(Vec, Item) end, List).

-spec vec_append_contracts(Left, Right) -> boolean() when Left :: int_list(), Right :: int_list().
vec_append_contracts(Left, Right) ->
    LeftVec = markdown_vec:from_list(Left),
    RightVec = markdown_vec:from_list(Right),
    Expected = Left ++ Right,
    markdown_vec:to_list(markdown_vec:append(LeftVec, RightVec)) =:= Expected andalso
        markdown_vec:to_list(markdown_vec:append(LeftVec, Right)) =:= Expected.

-spec vec_push_map_reverse_contracts(List, Extra) -> boolean() when List :: int_list(), Extra :: integer().
vec_push_map_reverse_contracts(List, Extra) ->
    Vec = markdown_vec:from_list(List),
    markdown_vec:to_list(markdown_vec:push(Vec, Extra)) =:= List ++ [Extra] andalso
        markdown_vec:to_list(markdown_vec:reverse(Vec)) =:= lists:reverse(List) andalso
        markdown_vec:to_list(markdown_vec:map(Vec, fun(Index, Item) -> {Index, Item + 1} end)) =:=
            indexed_increment(List).

-spec vec_option_contracts(List) -> boolean() when List :: int_list().
vec_option_contracts(List) ->
    Vec = markdown_vec:from_list(List),
    markdown_vec:first_option(Vec) =:= expected_first_option(List) andalso
        markdown_vec:last_option(Vec) =:= expected_last_option(List) andalso
        markdown_vec:pop_option(Vec) =:= expected_pop_option(List) andalso
        markdown_vec:get_option(Vec, length(List)) =:= none andalso
        lists:all(
            fun(Index) -> markdown_vec:get_option(Vec, Index) =:= {some, nth0(List, Index)} end, valid_indices(List)
        ).

-spec vec_indexed_contracts(List, Extra) -> boolean() when List :: int_list(), Extra :: integer().
vec_indexed_contracts(List, Extra) ->
    Vec = markdown_vec:from_list(List),
    lists:all(
        fun(Index) ->
            {TakenVec, TakenItem} = markdown_vec:take(Vec, Index),
            TakenItem =:= nth0(List, Index) andalso
                markdown_vec:to_list(TakenVec) =:= remove_at(List, Index) andalso
                markdown_vec:to_list(markdown_vec:remove(Vec, Index)) =:= remove_at(List, Index) andalso
                markdown_vec:to_list(markdown_vec:set(Vec, Index, Extra)) =:= replace_at(List, Index, Extra) andalso
                markdown_vec:to_list(markdown_vec:update(Vec, Index, fun(Item) -> Item + 1 end)) =:=
                    update_at(List, Index)
        end,
        valid_indices(List)
    ).

-spec vec_split_truncate_contracts(List) -> boolean() when List :: int_list().
vec_split_truncate_contracts(List) ->
    Vec = markdown_vec:from_list(List),
    lists:all(
        fun(Index) ->
            {KeepVec, DropVec} = markdown_vec:split_off(Vec, Index),
            markdown_vec:to_list(KeepVec) =:= lists:sublist(List, Index) andalso
                markdown_vec:to_list(DropVec) =:= lists:nthtail(Index, List) andalso
                markdown_vec:to_list(markdown_vec:truncate(Vec, Index)) =:= lists:sublist(List, Index)
        end,
        inclusive_indices(List)
    ).

-spec vec_iterator_reduce_contracts(List) -> boolean() when List :: int_list().
vec_iterator_reduce_contracts(List) ->
    Vec = markdown_vec:from_list(List),
    PrefixLength = length(List) div 2,
    iterator_to_list(markdown_vec:iterator(Vec, ordered)) =:= List andalso
        iterator_to_list(markdown_vec:iterator(Vec, reversed)) =:= lists:reverse(List) andalso
        iterator_to_list(markdown_vec:iterator(Vec, fun(Index, _Item) -> -Index end)) =:= lists:reverse(List) andalso
        markdown_vec:reduce(Vec, [], fun(_Index, Item, Acc) -> Acc ++ [Item] end) =:= List andalso
        markdown_vec:reduce(markdown_vec:iterator(Vec, reversed), [], fun(_Index, Item, Acc) -> Acc ++ [Item] end) =:=
            lists:reverse(List) andalso
        markdown_vec:reduce_right(Vec, [], fun(_Index, Item, Acc) -> Acc ++ [Item] end) =:= lists:reverse(List) andalso
        markdown_vec:reduce_while(Vec, [], prefix_collector(PrefixLength)) =:= lists:sublist(List, PrefixLength) andalso
        markdown_vec:reduce_right_while(Vec, [], suffix_collector(length(List), PrefixLength)) =:=
            lists:sublist(lists:reverse(List), PrefixLength).

-spec prefix_collector(Length) -> markdown_vec:reduce_while_func(integer(), int_list()) when
    Length :: non_neg_integer().
prefix_collector(Length) ->
    fun
        (Index, Item, Acc) when Index < Length ->
            {cont, Acc ++ [Item]};
        (_Index, _Item, Acc) ->
            {halt, Acc}
    end.

-spec suffix_collector(ListLength, Length) -> markdown_vec:reduce_while_func(integer(), int_list()) when
    ListLength :: non_neg_integer(), Length :: non_neg_integer().
suffix_collector(ListLength, Length) ->
    fun
        (Index, Item, Acc) when ListLength - Index =< Length ->
            {cont, Acc ++ [Item]};
        (_Index, _Item, Acc) ->
            {halt, Acc}
    end.

-spec iterator_to_list(Iterator) -> int_list() when Iterator :: markdown_vec:iterator(integer()).
iterator_to_list(Iterator = {{_, _}, #markdown_vec{}}) ->
    markdown_vec:to_list(Iterator);
iterator_to_list(none) ->
    [].

-spec expected_first_option(List) -> markdown_types:option(integer()) when List :: int_list().
expected_first_option([]) ->
    none;
expected_first_option([Item | _Rest]) ->
    {some, Item}.

-spec expected_last_option(List) -> markdown_types:option(integer()) when List :: int_list().
expected_last_option([]) ->
    none;
expected_last_option(List) ->
    {some, lists:last(List)}.

-spec expected_pop_option(List) -> {markdown_vec:t(integer()), markdown_types:option(integer())} when
    List :: int_list().
expected_pop_option([]) ->
    {markdown_vec:new(), none};
expected_pop_option(List) ->
    {Prefix, [Last]} = lists:split(length(List) - 1, List),
    {markdown_vec:from_list(Prefix), {some, Last}}.

-spec indexed_increment(List) -> [{non_neg_integer(), integer()}] when List :: int_list().
indexed_increment(List) ->
    indexed_increment(List, 0, []).

-spec indexed_increment(List, Index, Acc) -> [{non_neg_integer(), integer()}] when
    List :: int_list(), Index :: non_neg_integer(), Acc :: [{non_neg_integer(), integer()}].
indexed_increment([], _Index, Acc) ->
    lists:reverse(Acc);
indexed_increment([Item | Rest], Index, Acc) ->
    indexed_increment(Rest, Index + 1, [{Index, Item + 1} | Acc]).

-spec valid_indices(List) -> [non_neg_integer()] when List :: int_list().
valid_indices([]) ->
    [];
valid_indices(List) ->
    lists:seq(0, length(List) - 1).

-spec inclusive_indices(List) -> [non_neg_integer()] when List :: int_list().
inclusive_indices(List) ->
    lists:seq(0, length(List)).

-spec nth0(List, Index) -> integer() when List :: int_list(), Index :: non_neg_integer().
nth0(List, Index) ->
    lists:nth(Index + 1, List).

-spec remove_at(List, Index) -> int_list() when List :: int_list(), Index :: non_neg_integer().
remove_at(List, Index) ->
    {Prefix, [_Item | Suffix]} = lists:split(Index, List),
    Prefix ++ Suffix.

-spec replace_at(List, Index, Value) -> int_list() when
    List :: int_list(), Index :: non_neg_integer(), Value :: integer().
replace_at(List, Index, Value) ->
    {Prefix, [_Item | Suffix]} = lists:split(Index, List),
    Prefix ++ [Value | Suffix].

-spec update_at(List, Index) -> int_list() when List :: int_list(), Index :: non_neg_integer().
update_at(List, Index) ->
    {Prefix, [Item | Suffix]} = lists:split(Index, List),
    Prefix ++ [Item + 1 | Suffix].

-spec integer_list_option(Value) -> markdown_types:option(int_list()) when Value :: term().
integer_list_option(Value) when is_list(Value) ->
    integer_list_option(Value, []);
integer_list_option(_Value) ->
    none.

-spec integer_list_option(Value, Acc) -> markdown_types:option(int_list()) when
    Value :: term(), Acc :: int_list().
integer_list_option([], Acc) ->
    {some, lists:reverse(Acc)};
integer_list_option([Item | Rest], Acc) when is_integer(Item) ->
    integer_list_option(Rest, [Item | Acc]);
integer_list_option(_Value, _Acc) ->
    none.

-spec integer_option(Value) -> markdown_types:option(integer()) when Value :: term().
integer_option(Value) when is_integer(Value) ->
    {some, Value};
integer_option(_Value) ->
    none.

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
