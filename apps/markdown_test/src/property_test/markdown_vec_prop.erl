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
-module(markdown_vec_prop).
-moduledoc """
PropEr properties for `markdown_vec`.

The list-model property generates bounded integer lists, mirrors each generated
vector operation against Erlang list operations, and checks round-trip,
append, push, map, option, indexed, split, truncate, iterator, and reduce
contracts.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% Properties
-export([
    prop_vec_list_model_contracts/0
]).

-type int_list() :: [integer()].

%%%=============================================================================
%%% Properties
%%%=============================================================================

-spec prop_vec_list_model_contracts() -> proper:test().
prop_vec_list_model_contracts() ->
    ?FORALL(
        {Left, Right, Extra},
        {bounded_integer_list(), bounded_integer_list(), range(-20, 20)},
        vec_list_model_contracts(Left, Right, Extra)
    ).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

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
        markdown_vec:to_list(markdown_vec:from_iterator(markdown_vec:iterator(Vec, reversed))) =:=
            lists:reverse(List) andalso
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
iterator_to_list(Iterator) ->
    iterator_to_list(Iterator, []).

-spec iterator_to_list(Iterator, Acc) -> int_list() when
    Iterator :: markdown_vec:iterator(integer()), Acc :: int_list().
iterator_to_list(Iterator, Acc) ->
    case markdown_vec:next(Iterator) of
        none ->
            lists:reverse(Acc);
        {_Index, Item, NextIterator} ->
            iterator_to_list(NextIterator, [Item | Acc])
    end.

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
