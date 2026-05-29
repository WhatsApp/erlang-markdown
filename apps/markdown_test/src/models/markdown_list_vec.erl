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
-module(markdown_list_vec).
-moduledoc """
List-backed model for `markdown_vec` property tests.

The model uses ordinary Erlang lists to describe the expected behavior of a
persistent vector API. Indexes are zero-based, and update operations return a
new list value instead of changing the input in place. Capacity-only concerns
from mutable vector implementations are intentionally outside this model.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-26", modified => "2026-05-26"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

%% API
-export([
    append/2,
    contains/2,
    first/1,
    first_option/1,
    flatten/1,
    from/1,
    from_iterator/1,
    from_list/1,
    get/2,
    get_option/2,
    insert/3,
    is_empty/1,
    iterator/1,
    iterator/2,
    last/1,
    last_option/1,
    map/2,
    new/0,
    next/1,
    pop/1,
    pop_option/1,
    push/2,
    reduce/3,
    reduce_right/3,
    reduce_right_while/3,
    reduce_while/3,
    remove/2,
    remove_first/2,
    remove_last/2,
    reverse/1,
    set/3,
    set_last/2,
    size/1,
    sort/1,
    sort_by/2,
    sort_by_key/2,
    split_off/2,
    swap_remove/2,
    swap/3,
    take/2,
    to_list/1,
    truncate/2,
    update/3,
    update_last/2
]).

%% Types
-type index() :: non_neg_integer().
-type item() :: dynamic().
-type iterator() :: iterator(item()).
-type live_iterator(Item) :: {{ordered, index()} | {reversed, index()} | {custom, [{index(), Item}]}, t(Item)}.
-opaque iterator(Item) :: none | live_iterator(Item).
-type iterator_order() :: iterator_order(item()).
-type iterator_order(Item) :: ordered | reversed | key_func(Item) | order_func(Item).
-type key_func() :: key_func(item()).
-type key_func(Item) ::
    fun((Index :: index(), Item) -> Key :: dynamic()).
-type order_func() :: order_func(item()).
-type order_func(Item) ::
    fun((AIndex :: index(), AItem :: Item, BIndex :: index(), BItem :: Item) -> boolean()).
-type reduce_func() :: reduce_func(item()).
-type reduce_func(Item) :: reduce_func(Item, dynamic()).
-type reduce_func(Item, Acc) :: reduce_func(Item, Acc, Acc).
-type reduce_func(Item, AccIn, AccOut) ::
    fun((index(), Item, AccIn) -> AccOut).
-type reduce_while_func() :: reduce_while_func(item()).
-type reduce_while_func(Item) :: reduce_while_func(Item, dynamic()).
-type reduce_while_func(Item, Acc) :: reduce_while_func(Item, Acc, Acc).
-type reduce_while_func(Item, AccIn, AccOut) ::
    fun((index(), Item, AccIn) -> {cont, AccOut} | {halt, AccOut}).
-type t() :: t(item()).
-type t(Item) :: [Item].

-export_type([
    index/0,
    item/0,
    iterator/0,
    iterator/1,
    iterator_order/0,
    iterator_order/1,
    key_func/0,
    key_func/1,
    order_func/0,
    order_func/1,
    reduce_func/0,
    reduce_func/1,
    reduce_func/2,
    reduce_func/3,
    reduce_while_func/0,
    reduce_while_func/1,
    reduce_while_func/2,
    reduce_while_func/3,
    t/0,
    t/1
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-spec append(VecA, VecB | ListB) -> VecC when
    VecA :: t(Item), VecB :: t(Item), ListB :: [Item], VecC :: t(Item), Item :: item().
append(VecA, VecB) when is_list(VecA) andalso length(VecA) >= 0 andalso is_list(VecB) andalso length(VecB) >= 0 ->
    lists:append(VecA, VecB).

-spec contains(Vec, Item) -> Found when Vec :: t(Item), Item :: item(), Found :: boolean().
contains(Vec, Item) when is_list(Vec) andalso length(Vec) >= 0 ->
    lists:any(fun(Target) -> Target =:= Item end, Vec).

-spec first(Vec) -> Item when Vec :: t(Item), Item :: item().
first([Item | _Rest]) ->
    Item.

-spec first_option(Vec) -> OptionItem when Vec :: t(Item), Item :: item(), OptionItem :: markdown_types:option(Item).
first_option([]) ->
    none;
first_option(Vec) when is_list(Vec) andalso length(Vec) > 0 ->
    {some, first(Vec)}.

-spec flatten(Vec) -> FlattenedVec when
    Vec :: t(Item | NestedVec), NestedVec :: t(), Item :: item(), FlattenedVec :: t(Item).
flatten(Vec) when is_list(Vec) andalso length(Vec) >= 0 ->
    lists:flatten(Vec).

-spec from(Vec | List | Iterator) -> Vec when
    Vec :: t(Item), List :: [Item], Iterator :: iterator(Item), Item :: item().
from(Vec) when is_list(Vec) andalso length(Vec) >= 0 ->
    from_list(Vec);
from(Iterator = {{_, _}, Vec}) when is_list(Vec) andalso length(Vec) >= 0 ->
    from_iterator(Iterator).

-spec from_iterator(Iterator) -> Vec when Iterator :: iterator(Item), Item :: item(), Vec :: t(Item).
from_iterator(Iterator = {{_, _}, Vec}) when is_list(Vec) andalso length(Vec) >= 0 ->
    to_list(Iterator).

-spec from_list(List) -> Vec when List :: [Item], Item :: item(), Vec :: t(Item).
from_list(List) when is_list(List) andalso length(List) >= 0 ->
    List.

-spec get(Vec, Index) -> Item when Vec :: t(Item), Item :: item(), Index :: index().
get(Vec, Index) when is_list(Vec) andalso length(Vec) >= 0 andalso Index >= 0 andalso Index < length(Vec) ->
    lists:nth(Index + 1, Vec).

-spec get_option(Vec, Index) -> OptionItem when
    Vec :: t(Item), Item :: item(), Index :: index(), OptionItem :: markdown_types:option(Item).
get_option(Vec, Index) when is_list(Vec) andalso length(Vec) >= 0 andalso Index >= 0 andalso Index < length(Vec) ->
    {some, get(Vec, Index)};
get_option(Vec, Index) when is_list(Vec) andalso length(Vec) >= 0 andalso Index >= 0 ->
    none.

-spec insert(Vec, Index, Item) -> Vec when Vec :: t(Item), Item :: item(), Index :: index().
insert([], 0, Item) ->
    [Item];
insert(Vec, Index, Item) when is_list(Vec) andalso length(Vec) > 0 andalso Index >= 0 andalso Index < length(Vec) ->
    {Prefix, Suffix} = lists:split(Index, Vec),
    Prefix ++ [Item | Suffix].

-spec is_empty(Vec) -> IsEmpty when Vec :: t(), IsEmpty :: boolean().
is_empty([]) ->
    true;
is_empty(Vec) when is_list(Vec) andalso length(Vec) > 0 ->
    false.

-spec iterator(Vec) -> Iterator when Vec :: t(Item), Item :: item(), Iterator :: iterator(Item).
iterator(Vec) when is_list(Vec) andalso length(Vec) >= 0 ->
    iterator(Vec, ordered).

-spec iterator(Vec, Order) -> Iterator when
    Vec :: t(Item), Item :: item(), Order :: iterator_order(Item), Iterator :: iterator(Item).
iterator(Vec, ordered) when is_list(Vec) andalso length(Vec) >= 0 ->
    {{ordered, 0}, Vec};
iterator(Vec, reversed) when is_list(Vec) andalso length(Vec) >= 0 ->
    {{reversed, length(Vec)}, Vec};
iterator(Vec, KeyFun) when is_list(Vec) andalso length(Vec) >= 0 andalso is_function(KeyFun, 2) ->
    iterator(Vec, key_func_to_order_func(KeyFun));
iterator(Vec, OrderFun) when is_list(Vec) andalso length(Vec) >= 0 andalso is_function(OrderFun, 4) ->
    {{custom, iterator_internal(Vec, OrderFun)}, Vec}.

-spec last(Vec) -> Item when Vec :: t(Item), Item :: item().
last(Vec) when is_list(Vec) andalso length(Vec) > 0 ->
    lists:last(Vec).

-spec last_option(Vec) -> OptionItem when Vec :: t(Item), Item :: item(), OptionItem :: markdown_types:option(Item).
last_option([]) ->
    none;
last_option(Vec) when is_list(Vec) andalso length(Vec) > 0 ->
    {some, last(Vec)}.

-spec map(VecIn, MapFun) -> VecOut when
    VecIn :: t(ItemIn),
    ItemIn :: item(),
    MapFun :: fun((index(), ItemIn) -> ItemOut),
    ItemOut :: item(),
    VecOut :: t(ItemOut).
map(VecIn, MapFun) when is_list(VecIn) andalso length(VecIn) >= 0 andalso is_function(MapFun, 2) ->
    {VecOut, _Index} = lists:mapfoldl(
        fun(ItemIn, Index) ->
            {MapFun(Index, ItemIn), Index + 1}
        end,
        0,
        VecIn
    ),
    VecOut.

-spec new() -> Vec :: t().
new() ->
    [].

-spec next(Iterator) -> none | {Index, Item, NextIterator} when
    Index :: index(),
    Item :: item(),
    Iterator :: iterator(Item),
    NextIterator :: iterator(Item).
next({{ordered, Index}, Vec}) when
    is_list(Vec) andalso length(Vec) >= 0 andalso Index >= 0 andalso Index < length(Vec)
->
    Item = get(Vec, Index),
    NextIndex = Index + 1,
    NextIterator =
        case NextIndex of
            Size when Size =:= length(Vec) ->
                none;
            _ ->
                {{ordered, NextIndex}, Vec}
        end,
    {Index, Item, NextIterator};
next({{ordered, Index}, Vec}) when is_list(Vec) andalso length(Vec) >= 0 andalso Index =:= length(Vec) ->
    none;
next({{reversed, 0}, Vec}) when is_list(Vec) andalso length(Vec) >= 0 ->
    none;
next({{reversed, Index}, Vec}) when
    is_list(Vec) andalso length(Vec) >= 0 andalso Index > 0 andalso Index =< length(Vec)
->
    NextIndex = Index - 1,
    Item = get(Vec, NextIndex),
    NextIterator =
        case NextIndex of
            0 ->
                none;
            _ ->
                {{reversed, NextIndex}, Vec}
        end,
    {NextIndex, Item, NextIterator};
next({{custom, [{Index, Item} | Custom]}, Vec}) when is_list(Vec) andalso length(Vec) >= 0 ->
    NextIterator =
        case Custom of
            [] ->
                none;
            _ ->
                {{custom, Custom}, Vec}
        end,
    {Index, Item, NextIterator};
next({{custom, []}, Vec}) when is_list(Vec) andalso length(Vec) >= 0 ->
    none;
next(none) ->
    none.

-spec pop(Vec) -> {Vec, Item} when Vec :: t(Item), Item :: item().
pop(Vec) when is_list(Vec) andalso length(Vec) > 0 ->
    {Prefix, [Item]} = lists:split(length(Vec) - 1, Vec),
    {Prefix, Item}.

-spec pop_option(Vec) -> {Vec, OptionItem} when
    Vec :: t(Item), Item :: item(), OptionItem :: markdown_types:option(Item).
pop_option(Vec = []) ->
    {Vec, none};
pop_option(Vec) when is_list(Vec) andalso length(Vec) > 0 ->
    {VecOut, Item} = pop(Vec),
    {VecOut, {some, Item}}.

-spec push(Vec, Item) -> Vec when Vec :: t(Item), Item :: item().
push(Vec, Item) when is_list(Vec) andalso length(Vec) >= 0 ->
    lists:append(Vec, [Item]).

-spec set(Vec, Index, Item) -> Vec when Vec :: t(Item), Item :: item(), Index :: index().
set(Vec, Index, Item) when is_list(Vec) andalso length(Vec) >= 0 andalso Index >= 0 andalso Index < length(Vec) ->
    {Prefix, [_OldItem | Suffix]} = lists:split(Index, Vec),
    Prefix ++ [Item | Suffix].

-spec set_last(Vec, Item) -> Vec when Vec :: t(Item), Item :: item().
set_last(Vec, Item) when is_list(Vec) andalso length(Vec) >= 0 ->
    set(Vec, length(Vec) - 1, Item).

-spec reduce(Vec | Iterator, AccIn, Function) -> AccOut when
    Vec :: t(Item),
    Item :: item(),
    Iterator :: iterator(Item),
    AccIn :: dynamic(),
    Function :: reduce_func(Item, AccIn, AccOut),
    AccOut :: dynamic().
reduce(Vec, AccIn, Function) when is_list(Vec) andalso length(Vec) >= 0 andalso is_function(Function, 3) ->
    reduce_iterator(iterator(Vec), AccIn, Function);
reduce(Iterator = {{_, _}, Vec}, AccIn, Function) when
    is_list(Vec) andalso length(Vec) >= 0 andalso is_function(Function, 3)
->
    reduce_iterator(Iterator, AccIn, Function).

-spec reduce_right(Vec | Iterator, AccIn, Function) -> AccOut when
    Vec :: t(Item),
    Item :: item(),
    Iterator :: iterator(Item),
    AccIn :: dynamic(),
    Function :: reduce_func(Item, AccIn, AccOut),
    AccOut :: dynamic().
reduce_right(Vec, AccIn, Function) when is_list(Vec) andalso length(Vec) >= 0 andalso is_function(Function, 3) ->
    reduce_iterator(iterator(Vec, reversed), AccIn, Function);
reduce_right(Iterator = {{_, _}, Vec}, AccIn, Function) when
    is_list(Vec) andalso length(Vec) >= 0 andalso is_function(Function, 3)
->
    reduce_entries(lists:reverse(iterator_entries(Iterator)), AccIn, Function).

-spec reduce_right_while(Vec | Iterator, AccIn, Function) -> AccOut when
    Vec :: t(Item),
    Item :: item(),
    Iterator :: iterator(Item),
    AccIn :: dynamic(),
    Function :: reduce_while_func(Item, AccIn, AccOut),
    AccOut :: dynamic().
reduce_right_while(Vec, AccIn, Function) when is_list(Vec) andalso length(Vec) >= 0 andalso is_function(Function, 3) ->
    reduce_while_iterator(iterator(Vec, reversed), AccIn, Function);
reduce_right_while(Iterator = {{_, _}, Vec}, AccIn, Function) when
    is_list(Vec) andalso length(Vec) >= 0 andalso is_function(Function, 3)
->
    reduce_while_entries(lists:reverse(iterator_entries(Iterator)), AccIn, Function).

-spec reduce_while(Vec | Iterator, AccIn, Function) -> AccOut when
    Vec :: t(Item),
    Item :: item(),
    Iterator :: iterator(Item),
    AccIn :: dynamic(),
    Function :: reduce_while_func(Item, AccIn, AccOut),
    AccOut :: dynamic().
reduce_while(Vec, AccIn, Function) when is_list(Vec) andalso length(Vec) >= 0 andalso is_function(Function, 3) ->
    reduce_while_iterator(iterator(Vec), AccIn, Function);
reduce_while(Iterator = {{_, _}, Vec}, AccIn, Function) when
    is_list(Vec) andalso length(Vec) >= 0 andalso is_function(Function, 3)
->
    reduce_while_iterator(Iterator, AccIn, Function).

-spec remove(Vec, Index) -> Vec when Vec :: t(Item), Item :: item(), Index :: index().
remove(Vec, Index) when is_list(Vec) andalso length(Vec) >= 0 andalso Index >= 0 andalso Index < length(Vec) ->
    {VecOut, _Item} = take(Vec, Index),
    VecOut.

-spec remove_first(Vec, Item) -> Vec when Vec :: t(Item), Item :: item().
remove_first(Vec, Item) when is_list(Vec) andalso length(Vec) >= 0 ->
    remove_first(Vec, Item, []).

-spec remove_last(Vec, Item) -> Vec when Vec :: t(Item), Item :: item().
remove_last(Vec, Item) when is_list(Vec) andalso length(Vec) >= 0 ->
    lists:reverse(remove_first(lists:reverse(Vec), Item)).

-spec reverse(Vec) -> Vec when Vec :: t(Item), Item :: item().
reverse(Vec) when is_list(Vec) andalso length(Vec) >= 0 ->
    lists:reverse(Vec).

-spec size(Vec) -> Size when Vec :: t(), Size :: non_neg_integer().
size(Vec) when is_list(Vec) andalso length(Vec) >= 0 ->
    length(Vec).

-spec sort(Vec) -> SortedVec when
    Vec :: t(Item), Item :: item(), SortedVec :: t(Item).
sort(Vec) when is_list(Vec) andalso length(Vec) >= 0 ->
    lists:sort(Vec).

-spec sort_by(Vec, OrderFun) -> SortedVec when
    Vec :: t(Item), Item :: item(), OrderFun :: order_func(Item), SortedVec :: t(Item).
sort_by(Vec, OrderFun) when is_list(Vec) andalso length(Vec) >= 0 andalso is_function(OrderFun, 4) ->
    [Item || {_Index, Item} <- iterator_internal(Vec, OrderFun)].

-spec sort_by_key(Vec, KeyFun) -> SortedVec when
    Vec :: t(Item), Item :: item(), KeyFun :: key_func(Item), SortedVec :: t(Item).
sort_by_key(Vec, KeyFun) when is_list(Vec) andalso length(Vec) >= 0 andalso is_function(KeyFun, 2) ->
    sort_by(Vec, key_func_to_order_func(KeyFun)).

-spec split_off(Vec, Index) -> {KeepVec, DropVec} when
    Vec :: t(Item), Item :: item(), Index :: index(), KeepVec :: Vec, DropVec :: Vec.
split_off(Vec, 0) when is_list(Vec) andalso length(Vec) >= 0 ->
    {new(), Vec};
split_off(Vec, Index) when is_list(Vec) andalso length(Vec) >= 0 andalso Index > 0 andalso Index < length(Vec) ->
    lists:split(Index, Vec);
split_off(Vec, Index) when is_list(Vec) andalso length(Vec) >= 0 andalso Index =:= length(Vec) ->
    {Vec, new()}.

-spec swap(Vec, AIndex, BIndex) -> Vec when Vec :: t(Item), Item :: item(), AIndex :: index(), BIndex :: index().
swap(Vec, AIndex, BIndex) when
    is_list(Vec) andalso length(Vec) >= 0 andalso AIndex >= 0 andalso BIndex >= 0 andalso AIndex < length(Vec) andalso
        BIndex < length(Vec)
->
    AItem = get(Vec, AIndex),
    BItem = get(Vec, BIndex),
    set(set(Vec, AIndex, BItem), BIndex, AItem).

-spec swap_remove(Vec, Index) -> {Vec, Item} when Vec :: t(Item), Item :: item(), Index :: index().
swap_remove(Vec, Index) when is_list(Vec) andalso length(Vec) > 1 andalso Index >= 0 andalso Index + 1 < length(Vec) ->
    Item = get(Vec, Index),
    LastItem = last(Vec),
    VecWithoutLast = truncate(Vec, length(Vec) - 1),
    {set(VecWithoutLast, Index, LastItem), Item};
swap_remove(Vec, Index) when is_list(Vec) andalso length(Vec) > 1 andalso Index + 1 =:= length(Vec) ->
    pop(Vec);
swap_remove([Item], 0) ->
    {new(), Item}.

-spec take(Vec, Index) -> {Vec, Item} when Vec :: t(Item), Item :: item(), Index :: index().
take(Vec, Index) when is_list(Vec) andalso length(Vec) >= 0 andalso Index >= 0 andalso Index < length(Vec) ->
    {Prefix, [Item | Suffix]} = lists:split(Index, Vec),
    {Prefix ++ Suffix, Item}.

-spec to_list(VecOrIterator) -> List when
    VecOrIterator :: t(Item) | live_iterator(Item),
    Item :: item(),
    List :: [Item].
to_list(Vec) when is_list(Vec) andalso length(Vec) >= 0 ->
    Vec;
to_list(Iterator = {{_, _}, Vec}) when is_list(Vec) andalso length(Vec) >= 0 ->
    lists:reverse(reduce_iterator(Iterator, [], fun(_Index, Item, Items) -> [Item | Items] end)).

-spec truncate(Vec, Size) -> Vec when Vec :: t(Item), Item :: item(), Size :: non_neg_integer().
truncate(Vec, Size) when is_list(Vec) andalso length(Vec) >= 0 andalso Size =:= length(Vec) ->
    Vec;
truncate(Vec, 0) when is_list(Vec) andalso length(Vec) > 0 ->
    new();
truncate(Vec, NewSize) when is_list(Vec) andalso length(Vec) >= 0 andalso NewSize < length(Vec) ->
    {Prefix, _Suffix} = lists:split(NewSize, Vec),
    Prefix.

-spec update(Vec, Index, UpdateFun) -> Vec when
    Vec :: t(Item), Item :: item(), Index :: index(), UpdateFun :: fun((Item) -> Item).
update(Vec, Index, UpdateFun) when
    is_list(Vec) andalso length(Vec) >= 0 andalso Index >= 0 andalso Index < length(Vec) andalso
        is_function(UpdateFun, 1)
->
    set(Vec, Index, UpdateFun(get(Vec, Index))).

-spec update_last(Vec, UpdateFun) -> Vec when
    Vec :: t(Item), Item :: item(), UpdateFun :: fun((Item) -> Item).
update_last(Vec, UpdateFun) when is_list(Vec) andalso length(Vec) > 0 andalso is_function(UpdateFun, 1) ->
    update(Vec, length(Vec) - 1, UpdateFun).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec indexed_entries(Vec) -> Entries when
    Vec :: t(Item), Item :: item(), Entries :: [{index(), Item}].
indexed_entries(Vec) when is_list(Vec) andalso length(Vec) >= 0 ->
    indexed_entries(Vec, 0, []).

-spec indexed_entries(Vec, Index, Entries) -> Entries when
    Vec :: t(Item), Item :: item(), Index :: index(), Entries :: [{index(), Item}].
indexed_entries([], _Index, Entries) ->
    lists:reverse(Entries);
indexed_entries([Item | Rest], Index, Entries) ->
    indexed_entries(Rest, Index + 1, [{Index, Item} | Entries]).

-spec iterator_entries(Iterator) -> Entries when
    Iterator :: iterator(Item), Item :: item(), Entries :: [{index(), Item}].
iterator_entries(Iterator = {{_, _}, _Vec}) ->
    iterator_entries(Iterator, []).

-spec iterator_entries(Iterator, Entries) -> Entries when
    Iterator :: iterator(Item), Item :: item(), Entries :: [{index(), Item}].
iterator_entries(Iterator, Entries) ->
    case next(Iterator) of
        none ->
            lists:reverse(Entries);
        {Index, Item, NextIterator} ->
            iterator_entries(NextIterator, [{Index, Item} | Entries])
    end.

-spec iterator_internal(Vec, OrderFun) -> InternalIterator when
    Vec :: t(Item), Item :: item(), OrderFun :: order_func(Item), InternalIterator :: [{index(), Item}].
iterator_internal(Vec, OrderFun) when is_list(Vec) andalso length(Vec) >= 0 andalso is_function(OrderFun, 4) ->
    lists:sort(
        fun({AIndex, AItem}, {BIndex, BItem}) ->
            OrderFun(AIndex, AItem, BIndex, BItem)
        end,
        indexed_entries(Vec)
    ).

-spec key_func_to_order_func(KeyFun) -> OrderFun when
    KeyFun :: key_func(Item), OrderFun :: order_func(Item), Item :: item().
key_func_to_order_func(KeyFun) when is_function(KeyFun, 2) ->
    fun(AIndex, AItem, BIndex, BItem) ->
        AKey = KeyFun(AIndex, AItem),
        BKey = KeyFun(BIndex, BItem),
        AKey =< BKey
    end.

-spec reduce_entries(Entries, AccIn, Function) -> AccOut when
    Entries :: [{index(), Item}],
    Item :: item(),
    AccIn :: dynamic(),
    Function :: reduce_func(Item, AccIn, AccOut),
    AccOut :: dynamic().
reduce_entries([{Index, Item} | Entries], AccIn, Function) ->
    reduce_entries(Entries, Function(Index, Item, AccIn), Function);
reduce_entries([], AccIn, _Function) ->
    AccIn.

-spec reduce_iterator(Iterator, AccIn, Function) -> AccOut when
    Iterator :: iterator(Item),
    Item :: item(),
    AccIn :: dynamic(),
    Function :: reduce_func(Item, AccIn, AccOut),
    AccOut :: dynamic().
reduce_iterator(Iterator, AccIn, Function) ->
    case next(Iterator) of
        none ->
            AccIn;
        {Index, Item, NextIterator} ->
            reduce_iterator(NextIterator, Function(Index, Item, AccIn), Function)
    end.

-spec reduce_while_entries(Entries, AccIn, Function) -> AccOut when
    Entries :: [{index(), Item}],
    Item :: item(),
    AccIn :: dynamic(),
    Function :: reduce_while_func(Item, AccIn, AccOut),
    AccOut :: dynamic().
reduce_while_entries([{Index, Item} | Entries], AccIn, Function) ->
    case Function(Index, Item, AccIn) of
        {cont, AccOut} ->
            reduce_while_entries(Entries, AccOut, Function);
        {halt, AccOut} ->
            AccOut
    end;
reduce_while_entries([], AccIn, _Function) ->
    AccIn.

-spec reduce_while_iterator(Iterator, AccIn, Function) -> AccOut when
    Iterator :: iterator(Item),
    Item :: item(),
    AccIn :: dynamic(),
    Function :: reduce_while_func(Item, AccIn, AccOut),
    AccOut :: dynamic().
reduce_while_iterator(Iterator, AccIn, Function) ->
    case next(Iterator) of
        none ->
            AccIn;
        {Index, Item, NextIterator} ->
            case Function(Index, Item, AccIn) of
                {cont, AccOut} ->
                    reduce_while_iterator(NextIterator, AccOut, Function);
                {halt, AccOut} ->
                    AccOut
            end
    end.

-spec remove_first(Vec, Item, Acc) -> Vec when
    Vec :: t(Item), Item :: item(), Acc :: t(Item).
remove_first([], _Item, Acc) ->
    lists:reverse(Acc);
remove_first([Item | Rest], Item, Acc) ->
    lists:reverse(Acc, Rest);
remove_first([Head | Rest], Item, Acc) ->
    remove_first(Rest, Item, [Head | Acc]).
