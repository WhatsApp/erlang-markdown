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
-module(markdown_vec).
-moduledoc """
Persistent vector used by the markdown parser.

## Benchmark Snapshot

Measured with `markdown_vec_bench:run/0` on 20,000 elements. Times are
microseconds; lower is better.

| Operation                | `markdown_vec` | `markdown_list_vec` |
| ------------------------ | -------------: | ------------------: |
| `push`                   |           1874 |              873341 |
| `from_list`              |             83 |                  14 |
| `to_list`                |             85 |                  20 |
| `random_get`             |            101 |              129671 |
| `random_set`             |            641 |              438996 |
| `pop_100`                |              7 |               10133 |
| `truncate_drop1_x1000`   |            252 |              134289 |
| `truncate_half_x200`     |             21 |               19624 |
| `truncate_one_x200`      |              6 |                8110 |
| `append_split_100`       |           4893 |               11863 |
| `insert_front_20`        |           1046 |                 430 |
| `insert_mid_20`          |            753 |                2120 |
| `insert_end_20`          |              2 |                4088 |
| `remove_front_20`        |           1065 |                 819 |
| `remove_mid_20`          |            784 |                2421 |
| `remove_end_20`          |              2 |                3799 |
| `take_front_20`          |           1132 |                 412 |
| `take_mid_20`            |            802 |                2232 |
| `take_end_20`            |              1 |                3474 |

The vector stores entries in a canonical, base-16 persistent tree adapted from
OTP 29 `array` internals. Equal logical vectors are structurally equal Erlang
terms, and entries are wrapped as `none | {some, Item}` so values such as
`none`, `undefined`, and `[]` can be stored safely.

The exported API keeps ordinary zero-based vector semantics. Indexed lookups and
updates copy only the path through the tree. Right-end edits are optimized for
parser stacks; bulk operations rebuild from leaf chunks so canonical equality is
preserved.

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2025-03-04", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_vec.hrl").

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

%% Internal Types
-type segment(Item) :: {range, index(), non_neg_integer()} | {item, Item}.
-type entry(Item) :: none | {some, Item}.
-type elements(_Type) :: dynamic().

-type leaf(_Item) :: dynamic().
-type root() :: root(item()).
-type root(Item) :: elements(entry(Item)).
-type tree() :: tree(item()).
-type tree(Item) :: items(Item).

%% Types
-type index() :: non_neg_integer().
-type item() :: dynamic().
-type items() :: items(item()).
-type items(Item) :: {Bits :: non_neg_integer(), Elements :: elements(entry(Item))}.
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
-type t(Item) :: #markdown_vec{items :: items(Item)}.

-export_type([
    index/0,
    item/0,
    items/0,
    items/1,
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

%% Macros
-define(SHIFT, 4).
-define(LEAFSIZE, 16).
-define(MASK, 15).
-define(SHIFT_LIMIT, 128).
-define(EMPTY_TREE, {none, none, none, none, none, none, none, none, none, none, none, none, none, none, none, none}).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Return a canonical vector containing all items from `VecA` followed by `VecB` or
`ListB`.
""".
-spec append(VecA, VecB | ListB) -> VecC when
    VecA :: t(Item), VecB :: t(Item), ListB :: [Item], VecC :: t(Item), Item :: item().
append(VecA = #markdown_vec{}, VecB = #markdown_vec{}) ->
    append_vec(VecA, VecB);
append(VecA = #markdown_vec{}, ListB) when is_list(ListB) andalso length(ListB) >= 0 ->
    append(VecA, from_list(ListB)).

-doc "Return `true` when `Item` occurs in `Vec`.".
-spec contains(Vec, Item) -> Found when Vec :: t(Item), Item :: item(), Found :: boolean().
contains(#markdown_vec{size = 0}, _Item) ->
    false;
contains(Vec = #markdown_vec{}, Item) ->
    {Item, Found} = reduce_while(Vec, {Item, false}, fun collect_contains/3),
    Found.

-doc "Return the first item; the vector must be non-empty.".
-spec first(Vec) -> Item when Vec :: t(Item), Item :: item().
first(#markdown_vec{items = Items, size = Size}) when Size > 0 ->
    {some, Item} = tree_get(Items, 0),
    Item.

-doc "Return `{some, Item}` for the first item, or `none` for an empty vector.".
-spec first_option(Vec) -> OptionItem when Vec :: t(Item), Item :: item(), OptionItem :: markdown_types:option(Item).
first_option(#markdown_vec{size = 0}) ->
    none;
first_option(#markdown_vec{items = Items, size = Size}) when Size > 0 ->
    tree_get(Items, 0).

-doc "Flatten one level by replacing nested vectors with their items.".
-spec flatten(Vec) -> FlattenedVec when
    Vec :: t(Item | NestedVec), NestedVec :: t(), Item :: item(), FlattenedVec :: t(Item).
flatten(Vec = #markdown_vec{size = 0}) ->
    Vec;
flatten(Vec = #markdown_vec{}) ->
    reduce(Vec, new(), fun collect_flatten/3).

-doc "Convert a vector, list, or vector iterator into a vector.".
-spec from(Vec | List | Iterator) -> Vec when
    Vec :: t(Item), List :: [Item], Iterator :: iterator(Item), Item :: item().
from(Vec = #markdown_vec{}) ->
    Vec;
from(List) when is_list(List) andalso length(List) >= 0 ->
    from_list(List);
from(Iterator = {{_, _}, #markdown_vec{}}) ->
    from_iterator(Iterator).

-doc "Collect the remaining items from an iterator into a canonical vector.".
-spec from_iterator(Iterator) -> Vec when Iterator :: iterator(Item), Item :: item(), Vec :: t(Item).
from_iterator(Iterator = {{_, _}, #markdown_vec{}}) ->
    from_list(iterator_to_items(Iterator)).

-doc "Build a canonical vector from `List`.".
-spec from_list(List) -> Vec when List :: [Item], Item :: item(), Vec :: t(Item).
from_list([]) ->
    new();
from_list(List) when is_list(List) andalso length(List) > 0 ->
    Size = length(List),
    Bits = root_bits_for_size(Size),
    Root = build_root(build_leaves(List), 0, Bits),
    #markdown_vec{items = {Bits, Root}, size = Size}.

-doc "Return the item at zero-based `Index`; the index must be in bounds.".
-spec get(Vec, Index) -> Item when Vec :: t(Item), Item :: item(), Index :: index().
get(#markdown_vec{items = Items, size = Size}, Index) when Index >= 0 andalso Index < Size ->
    {some, Item} = tree_get(Items, Index),
    Item.

-doc "Return `{some, Item}` at zero-based `Index`, or `none` when out of bounds.".
-spec get_option(Vec, Index) -> OptionItem when
    Vec :: t(Item), Item :: item(), Index :: index(), OptionItem :: markdown_types:option(Item).
get_option(Vec = #markdown_vec{size = Size}, Index) when Index >= 0 andalso Index < Size ->
    {some, get(Vec, Index)};
get_option(#markdown_vec{}, Index) when Index >= 0 ->
    none.

-doc "Insert `Item` before zero-based `Index`, returning a canonical vector.".
-spec insert(Vec, Index, Item) -> Vec when Vec :: t(Item), Item :: item(), Index :: index().
insert(Vec = #markdown_vec{size = Size}, Index, Item) when Index >= 0 andalso Index < Size ->
    case Size - Index =< ?SHIFT_LIMIT of
        true ->
            insert_shift(Vec, Index, Item);
        false ->
            segments_to_vec(Vec, [{range, 0, Index}, {item, Item}, {range, Index, Size - Index}], Size + 1)
    end;
insert(#markdown_vec{size = 0}, 0, Item) ->
    from_list([Item]).

-doc "Return `true` when `Vec` has no items.".
-spec is_empty(Vec) -> IsEmpty when Vec :: t(), IsEmpty :: boolean().
is_empty(#markdown_vec{size = 0}) -> true;
is_empty(#markdown_vec{size = Size}) when Size > 0 -> false.

-doc "Return an ordered iterator over `Vec`.".
-spec iterator(Vec) -> Iterator when Vec :: t(Item), Item :: item(), Iterator :: iterator(Item).
iterator(Vec = #markdown_vec{}) ->
    iterator(Vec, ordered).

-doc """
Return an iterator over `Vec` using `ordered`, `reversed`, a key function, or a
custom order function.
""".
-spec iterator(Vec, Order) -> Iterator when
    Vec :: t(Item), Item :: item(), Order :: iterator_order(Item), Iterator :: iterator(Item).
iterator(Vec = #markdown_vec{}, ordered) ->
    {{ordered, 0}, Vec};
iterator(Vec = #markdown_vec{size = Size}, reversed) ->
    {{reversed, Size}, Vec};
iterator(Vec = #markdown_vec{}, KeyFun) when is_function(KeyFun, 2) ->
    OrderFun = key_func_to_order_func(KeyFun),
    iterator(Vec, OrderFun);
iterator(Vec = #markdown_vec{}, OrderFun) when is_function(OrderFun, 4) ->
    IteratorInternal = iterator_internal(Vec, OrderFun),
    {{custom, IteratorInternal}, Vec}.

-doc "Return the last item; the vector must be non-empty.".
-spec last(Vec) -> Item when Vec :: t(Item), Item :: item().
last(#markdown_vec{items = Items, size = Size}) when Size > 0 ->
    {some, Item} = tree_get(Items, Size - 1),
    Item.

-doc "Return `{some, Item}` for the last item, or `none` for an empty vector.".
-spec last_option(Vec) -> OptionItem when Vec :: t(Item), Item :: item(), OptionItem :: markdown_types:option(Item).
last_option(#markdown_vec{size = 0}) ->
    none;
last_option(#markdown_vec{items = Items, size = Size}) when Size > 0 ->
    tree_get(Items, Size - 1).

-doc "Map each item with its zero-based index into a canonical vector.".
-spec map(VecIn, MapFun) -> VecOut when
    VecIn :: t(ItemIn),
    ItemIn :: item(),
    MapFun :: fun((index(), ItemIn) -> ItemOut),
    ItemOut :: item(),
    VecOut :: t(ItemOut).
map(VecIn = #markdown_vec{}, MapFun) when is_function(MapFun, 2) ->
    from_list(
        reduce_right(VecIn, [], fun(Index, ItemIn, Items) ->
            [MapFun(Index, ItemIn) | Items]
        end)
    ).

-doc "Return the canonical empty vector.".
-spec new() -> Vec :: t().
new() ->
    #markdown_vec{
        items = empty_items(),
        size = 0
    }.

-doc "Advance an iterator, returning `none` at the end.".
-spec next(Iterator) -> none | {Index, Item, NextIterator} when
    Index :: index(),
    Item :: item(),
    Iterator :: iterator(Item),
    NextIterator :: iterator(Item).
next({{ordered, Index}, Vec = #markdown_vec{size = Size}}) when Index >= 0 andalso Index < Size ->
    Item = get(Vec, Index),
    NextIterator =
        case Index + 1 of
            Size ->
                none;
            NextIndex ->
                {{ordered, NextIndex}, Vec}
        end,
    {Index, Item, NextIterator};
next({{ordered, Size}, _Vec = #markdown_vec{size = Size}}) ->
    none;
next({{reversed, 0}, _Vec = #markdown_vec{}}) ->
    none;
next({{reversed, Index}, Vec = #markdown_vec{size = Size}}) when Index > 0 andalso Index =< Size ->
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
next({{custom, [{Index, Item} | Custom]}, Vec = #markdown_vec{}}) ->
    NextIterator =
        case Custom of
            [_ | _] ->
                {{custom, Custom}, Vec};
            [] ->
                none
        end,
    {Index, Item, NextIterator};
next({{custom, []}, #markdown_vec{}}) ->
    none;
next(none) ->
    none.

-doc "Remove and return the last item; the vector must be non-empty.".
-spec pop(Vec) -> {Vec, Item} when Vec :: t(Item), Item :: item().
pop(Vec1 = #markdown_vec{size = Size1}) when Size1 > 0 ->
    Size2 = Size1 - 1,
    Item = get(Vec1, Size2),
    Vec2 = truncate(Vec1, Size2),
    {Vec2, Item}.

-doc "Remove the last item when present, returning `none` for an empty vector.".
-spec pop_option(Vec) -> {Vec, OptionItem} when
    Vec :: t(Item), Item :: item(), OptionItem :: markdown_types:option(Item).
pop_option(Vec = #markdown_vec{size = 0}) ->
    {Vec, none};
pop_option(Vec1 = #markdown_vec{}) ->
    {Vec2, Item} = pop(Vec1),
    {Vec2, {some, Item}}.

-doc "Append `Item` to the right end of `Vec`.".
-spec push(Vec, Item) -> Vec when Vec :: t(Item), Item :: item().
push(#markdown_vec{items = Items1 = {Bits1, _Root1}, size = Size1}, Item) ->
    Size2 = Size1 + 1,
    Items2 =
        case Size1 > 0 andalso Size2 =< (1 bsl (Bits1 + ?SHIFT)) of
            true ->
                Items1;
            false ->
                grow_items(Items1, Size2)
        end,
    Items3 = tree_set(Items2, Size1, {some, Item}),
    #markdown_vec{items = Items3, size = Size2}.

-doc "Fold items from left to right with their zero-based indexes.".
-spec reduce(Vec | Iterator, AccIn, Function) -> AccOut when
    Vec :: t(Item),
    Item :: item(),
    Iterator :: iterator(Item),
    AccIn :: dynamic(),
    Function :: reduce_func(Item, AccIn, AccOut),
    AccOut :: dynamic().
reduce(#markdown_vec{items = {Bits, Root}, size = Size}, AccIn, Function) when is_function(Function, 3) ->
    tree_foldl(Root, Bits, Size, Function, AccIn);
reduce(Iterator = {{_, _}, #markdown_vec{}}, AccIn, Function) when is_function(Function, 3) ->
    reduce_iterator(Iterator, AccIn, Function).

-doc "Fold items from right to left with their zero-based indexes.".
-spec reduce_right(Vec | Iterator, AccIn, Function) -> AccOut when
    Vec :: t(Item),
    Item :: item(),
    Iterator :: iterator(Item),
    AccIn :: dynamic(),
    Function :: reduce_func(Item, AccIn, AccOut),
    AccOut :: dynamic().
reduce_right(#markdown_vec{items = {Bits, Root}, size = Size}, AccIn, Function) when is_function(Function, 3) ->
    tree_foldr(Root, Bits, Size, Function, AccIn);
reduce_right(Iterator = {{_, _}, #markdown_vec{}}, AccIn, Function) when is_function(Function, 3) ->
    reduce_right_iterator(Iterator, AccIn, Function, []).

-doc "Fold items from right to left until the reducer returns `{halt, Acc}`.".
-spec reduce_right_while(Vec | Iterator, AccIn, Function) -> AccOut when
    Vec :: t(Item),
    Item :: item(),
    Iterator :: iterator(Item),
    AccIn :: dynamic(),
    Function :: reduce_while_func(Item, AccIn, AccOut),
    AccOut :: dynamic().
reduce_right_while(#markdown_vec{items = {Bits, Root}, size = Size}, AccIn, Function) when is_function(Function, 3) ->
    {_Action, AccOut} = tree_foldr_while(Root, Bits, Size, Function, AccIn),
    AccOut;
reduce_right_while(Iterator = {{_, _}, #markdown_vec{}}, AccIn, Function) when is_function(Function, 3) ->
    reduce_right_while_iterator(Iterator, AccIn, Function, []).

-doc "Fold items from left to right until the reducer returns `{halt, Acc}`.".
-spec reduce_while(Vec | Iterator, AccIn, Function) -> AccOut when
    Vec :: t(Item),
    Item :: item(),
    Iterator :: iterator(Item),
    AccIn :: dynamic(),
    Function :: reduce_while_func(Item, AccIn, AccOut),
    AccOut :: dynamic().
reduce_while(#markdown_vec{items = {Bits, Root}, size = Size}, AccIn, Function) when is_function(Function, 3) ->
    {_Action, AccOut} = tree_foldl_while(Root, Bits, Size, Function, AccIn),
    AccOut;
reduce_while(Iterator = {{_, _}, #markdown_vec{}}, AccIn, Function) when is_function(Function, 3) ->
    reduce_while_iterator(Iterator, AccIn, Function).

-doc "Remove the item at zero-based `Index`.".
-spec remove(Vec, Index) -> Vec when Vec :: t(Item), Item :: item(), Index :: index().
remove(Vec1 = #markdown_vec{size = Size}, Index) when Index >= 0 andalso Index < Size ->
    {Vec2, _Item} = take(Vec1, Index),
    Vec2.

-doc "Remove the first item equal to `Item`, or return `Vec` unchanged.".
-spec remove_first(Vec, Item) -> Vec when Vec :: t(Item), Item :: item().
remove_first(Vec = #markdown_vec{size = 0}, _Item) ->
    Vec;
remove_first(Vec1 = #markdown_vec{}, Item) ->
    case reduce_while(Vec1, {Item, Vec1}, fun collect_remove_first/3) of
        {Item, Vec1} ->
            %% Not found.
            Vec1;
        {Item, Vec2} ->
            %% Found and removed leftmost Item.
            Vec2
    end.

-doc "Remove the last item equal to `Item`, or return `Vec` unchanged.".
-spec remove_last(Vec, Item) -> Vec when Vec :: t(Item), Item :: item().
remove_last(Vec = #markdown_vec{size = 0}, _Item) ->
    Vec;
remove_last(Vec1 = #markdown_vec{}, Item) ->
    case reduce_right_while(Vec1, {Item, Vec1}, fun collect_remove_first/3) of
        {Item, Vec1} ->
            %% Not found.
            Vec1;
        {Item, Vec2} ->
            %% Found and removed rightmost Item.
            Vec2
    end.

-doc "Return a canonical vector with items in reverse order.".
-spec reverse(Vec) -> Vec when Vec :: t(Item), Item :: item().
reverse(Vec = #markdown_vec{}) ->
    from_list(reduce(Vec, [], fun(_Index, Item, Items) -> [Item | Items] end)).

-doc "Replace the item at zero-based `Index`.".
-spec set(Vec, Index, Item) -> Vec when Vec :: t(Item), Item :: item(), Index :: index().
set(#markdown_vec{items = Items1, size = Size}, Index, Item) when Index >= 0 andalso Index < Size ->
    Items2 = tree_set(Items1, Index, {some, Item}),
    #markdown_vec{items = Items2, size = Size}.

-doc "Replace the last item; the vector must be non-empty.".
-spec set_last(Vec, Item) -> Vec when Vec :: t(Item), Item :: item().
set_last(Vec1 = #markdown_vec{size = Size}, Item) when Size >= 0 ->
    Vec2 = set(Vec1, ?MODULE:size(Vec1) - 1, Item),
    Vec2.

-doc "Return the number of items in `Vec`.".
-spec size(Vec) -> Size when Vec :: t(), Size :: non_neg_integer().
size(#markdown_vec{size = Size}) ->
    Size.

-doc "Return a canonical vector sorted with Erlang term ordering.".
-spec sort(Vec) -> SortedVec when
    Vec :: t(Item), Item :: item(), SortedVec :: t(Item).
sort(Vec = #markdown_vec{}) ->
    from_list(lists:sort(to_list(Vec))).

-doc "Return a canonical vector sorted by a custom index-aware ordering.".
-spec sort_by(Vec, OrderFun) -> SortedVec when
    Vec :: t(Item), Item :: item(), OrderFun :: order_func(Item), SortedVec :: t(Item).
sort_by(Vec = #markdown_vec{}, OrderFun) when is_function(OrderFun, 4) ->
    InternalIterator = iterator_internal(Vec, OrderFun),
    from_list([Item || {_Index, Item} <- InternalIterator]).

-doc "Return a canonical vector sorted by keys produced from index and item.".
-spec sort_by_key(Vec, KeyFun) -> SortedVec when
    Vec :: t(Item), Item :: item(), KeyFun :: key_func(Item), SortedVec :: t(Item).
sort_by_key(Vec = #markdown_vec{}, KeyFun) when is_function(KeyFun, 2) ->
    OrderFun = key_func_to_order_func(KeyFun),
    sort_by(Vec, OrderFun).

-doc "Split `Vec` at zero-based `Index` into `{KeepVec, DropVec}`.".
-spec split_off(Vec, Index) -> {KeepVec, DropVec} when
    Vec :: t(Item), Item :: item(), Index :: index(), KeepVec :: Vec, DropVec :: Vec.
split_off(Vec = #markdown_vec{}, 0) ->
    {new(), Vec};
split_off(Vec = #markdown_vec{size = Size}, Index) when Index > 0 andalso Index < Size ->
    {truncate(Vec, Index), range_to_vec(Vec, Index, Size - Index)};
split_off(Vec = #markdown_vec{size = Size}, Size) ->
    {Vec, new()}.

-doc "Swap the items at zero-based indexes `AIndex` and `BIndex`.".
-spec swap(Vec, AIndex, BIndex) -> Vec when Vec :: t(Item), Item :: item(), AIndex :: index(), BIndex :: index().
swap(Vec1 = #markdown_vec{size = Size}, AIndex, BIndex) when
    AIndex >= 0 andalso BIndex >= 0 andalso AIndex < Size andalso BIndex < Size
->
    AItem = get(Vec1, AIndex),
    BItem = get(Vec1, BIndex),
    set(set(Vec1, BIndex, AItem), AIndex, BItem).

-doc """
Remove and return the item at `Index` by moving the last item into its place.

This does not preserve item order.
""".
-spec swap_remove(Vec, Index) -> {Vec, Item} when Vec :: t(Item), Item :: item(), Index :: index().
swap_remove(Vec1 = #markdown_vec{size = Size1}, Index) when
    Size1 > 1 andalso Index >= 0 andalso Index + 1 < Size1
->
    Size2 = Size1 - 1,
    Item = get(Vec1, Index),
    LastItem = get(Vec1, Size2),
    Vec2 = truncate(set(Vec1, Index, LastItem), Size2),
    {Vec2, Item};
swap_remove(Vec1 = #markdown_vec{size = Size1}, Index) when Size1 > 1 andalso Index + 1 =:= Size1 ->
    pop(Vec1);
swap_remove(Vec1 = #markdown_vec{size = 1}, 0) ->
    {Vec2, Item} = pop(Vec1),
    {Vec2, Item}.

-doc "Remove and return the item at zero-based `Index` while preserving order.".
-spec take(Vec, Index) -> {Vec, Item} when Vec :: t(Item), Item :: item(), Index :: index().
take(Vec = #markdown_vec{size = Size}, Index) when Index >= 0 andalso Index < Size ->
    case Size - Index =< ?SHIFT_LIMIT of
        true ->
            take_shift(Vec, Index);
        false ->
            Item = get(Vec, Index),
            Vec2 = segments_to_vec(Vec, [{range, 0, Index}, {range, Index + 1, Size - Index - 1}], Size - 1),
            {Vec2, Item}
    end.

-doc "Convert a vector or live iterator to a list.".
-spec to_list(VecOrIterator) -> List when
    VecOrIterator :: t(Item) | live_iterator(Item),
    Item :: item(),
    List :: [Item].
to_list(#markdown_vec{items = {Bits, Root}, size = Size}) ->
    tree_to_list(Root, Bits, Size, []);
to_list(Iterator = {{_, _}, #markdown_vec{}}) ->
    iterator_to_items(Iterator).

-doc "Return a canonical vector containing the first `Size` items.".
-spec truncate(Vec, Size) -> Vec when Vec :: t(Item), Item :: item(), Size :: non_neg_integer().
truncate(Vec = #markdown_vec{size = Size}, Size) ->
    Vec;
truncate(#markdown_vec{size = OldSize}, 0) when OldSize > 0 ->
    new();
truncate(#markdown_vec{items = Items, size = OldSize}, NewSize) when OldSize =:= NewSize + 1 ->
    #markdown_vec{items = truncate_drop_one(Items, NewSize), size = NewSize};
truncate(#markdown_vec{items = Items, size = OldSize}, NewSize) when NewSize >= 0 andalso NewSize < OldSize ->
    #markdown_vec{items = truncate_items(Items, OldSize, NewSize), size = NewSize}.

-doc "Update the item at zero-based `Index` with `UpdateFun`.".
-spec update(Vec, Index, UpdateFun) -> Vec when
    Vec :: t(Item), Item :: item(), Index :: index(), UpdateFun :: fun((Item) -> Item).
update(Vec1 = #markdown_vec{size = Size}, Index, UpdateFun) when
    Index >= 0 andalso Index < Size andalso is_function(UpdateFun, 1)
->
    set(Vec1, Index, UpdateFun(get(Vec1, Index))).

-doc "Update the last item with `UpdateFun`; the vector must be non-empty.".
-spec update_last(Vec, UpdateFun) -> Vec when
    Vec :: t(Item), Item :: item(), UpdateFun :: fun((Item) -> Item).
update_last(Vec1 = #markdown_vec{size = Size}, UpdateFun) when Size > 0 andalso is_function(UpdateFun, 1) ->
    update(Vec1, Size - 1, UpdateFun).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-compile(
    {inline, [
        empty_tree/0,
        leaf_shift_left_one/2,
        leaf_shift_right_one/2,
        min_int/2,
        root_bits_for_size/1,
        tree_get/2,
        tree_get_leaf/2,
        tree_set/3
    ]}
).

-spec build_leaves(List) -> Leaves when List :: [Item], Item :: item(), Leaves :: [root(Item)].
build_leaves(List) ->
    lists:reverse(build_leaves(List, [])).

-spec build_leaves(List, Leaves) -> Leaves when List :: [Item], Item :: item(), Leaves :: [root(Item)].
build_leaves([], Leaves) ->
    Leaves;
build_leaves([I01, I02, I03, I04, I05, I06, I07, I08, I09, I10, I11, I12, I13, I14, I15, I16 | Rest], Leaves) ->
    Leaf =
        {
            {some, I01},
            {some, I02},
            {some, I03},
            {some, I04},
            {some, I05},
            {some, I06},
            {some, I07},
            {some, I08},
            {some, I09},
            {some, I10},
            {some, I11},
            {some, I12},
            {some, I13},
            {some, I14},
            {some, I15},
            {some, I16}
        },
    build_leaves(Rest, [Leaf | Leaves]);
build_leaves(List, Leaves) ->
    {Leaf, Rest} = take_leaf(List, 0, empty_tree()),
    build_leaves(Rest, [Leaf | Leaves]).

-spec build_parent_level(Nodes) -> ParentNodes when Nodes :: [root(Item)], ParentNodes :: [root(Item)], Item :: item().
build_parent_level(Nodes) ->
    lists:reverse(build_parent_level(Nodes, [])).

-spec build_parent_level(Nodes, ParentNodes) -> ParentNodes when
    Nodes :: [root(Item)], ParentNodes :: [root(Item)], Item :: item().
build_parent_level([], ParentNodes) ->
    ParentNodes;
build_parent_level(
    [C01, C02, C03, C04, C05, C06, C07, C08, C09, C10, C11, C12, C13, C14, C15, C16 | Rest], ParentNodes
) ->
    ParentNode = {C01, C02, C03, C04, C05, C06, C07, C08, C09, C10, C11, C12, C13, C14, C15, C16},
    build_parent_level(Rest, [ParentNode | ParentNodes]);
build_parent_level(Nodes, ParentNodes) ->
    {ParentNode, Rest} = take_children(Nodes, 0, empty_tree()),
    build_parent_level(Rest, [ParentNode | ParentNodes]).

-spec build_root(Nodes, Bits, TargetBits) -> Root when
    Nodes :: [root(Item)],
    Bits :: non_neg_integer(),
    TargetBits :: non_neg_integer(),
    Root :: root(Item),
    Item :: item().
build_root([Root], Bits, Bits) ->
    Root;
build_root(Nodes, Bits, TargetBits) when Bits < TargetBits ->
    build_root(build_parent_level(Nodes), Bits + ?SHIFT, TargetBits).

-spec append_vec(VecA, VecB) -> VecC when VecA :: t(Item), VecB :: t(Item), VecC :: t(Item), Item :: item().
append_vec(_VecA = #markdown_vec{size = 0}, VecB = #markdown_vec{}) ->
    VecB;
append_vec(VecA = #markdown_vec{}, _VecB = #markdown_vec{size = 0}) ->
    VecA;
append_vec(#markdown_vec{items = ItemsA, size = SizeA}, #markdown_vec{items = ItemsB, size = SizeB}) ->
    SizeC = SizeA + SizeB,
    Leaves = source_ranges_to_leaves([{ItemsA, 0, SizeA}, {ItemsB, 0, SizeB}]),
    Bits = root_bits_for_size(SizeC),
    Root = build_root(Leaves, 0, Bits),
    #markdown_vec{items = {Bits, Root}, size = SizeC}.

-spec build_truncated_leaf(Items, NewSize) -> Leaf when
    Items :: tree(Item), NewSize :: pos_integer(), Leaf :: leaf(Item), Item :: item().
build_truncated_leaf(Items, NewSize) ->
    build_truncated_leaf(Items, 0, NewSize, empty_tree()).

-spec build_truncated_leaf(Items, Index, NewSize, Leaf) -> Leaf when
    Items :: tree(Item),
    Index :: non_neg_integer(),
    NewSize :: pos_integer(),
    Leaf :: leaf(Item),
    Item :: item().
build_truncated_leaf(_Items, NewSize, NewSize, Leaf) ->
    Leaf;
build_truncated_leaf(Items, Index, NewSize, Leaf1) when Index < NewSize ->
    Leaf2 = setelement(Index + 1, Leaf1, tree_get(Items, Index)),
    build_truncated_leaf(Items, Index + 1, NewSize, Leaf2).

-spec clear_children(Node, ChildIndex, LastChildIndex) -> Node when
    Node :: root(Item), ChildIndex :: non_neg_integer(), LastChildIndex :: integer(), Item :: item().
clear_children(Node, ChildIndex, LastChildIndex) when ChildIndex > LastChildIndex ->
    Node;
clear_children(Node, ChildIndex, LastChildIndex) when LastChildIndex =:= ?MASK ->
    clear_from(Node, ChildIndex);
clear_children(Node1, ChildIndex, LastChildIndex) ->
    clear_children(setelement(ChildIndex + 1, Node1, none), ChildIndex + 1, LastChildIndex).

-spec clear_from(Node, ChildIndex) -> Node when
    Node :: root(Item), ChildIndex :: non_neg_integer(), Item :: item().
clear_from(_Node, 0) ->
    empty_tree();
clear_from(Node, 1) ->
    {element(1, Node), none, none, none, none, none, none, none, none, none, none, none, none, none, none, none};
clear_from(Node, 2) ->
    {
        element(1, Node),
        element(2, Node),
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none
    };
clear_from(Node, 3) ->
    {
        element(1, Node),
        element(2, Node),
        element(3, Node),
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none
    };
clear_from(Node, 4) ->
    {
        element(1, Node),
        element(2, Node),
        element(3, Node),
        element(4, Node),
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none
    };
clear_from(Node, 5) ->
    {
        element(1, Node),
        element(2, Node),
        element(3, Node),
        element(4, Node),
        element(5, Node),
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none
    };
clear_from(Node, 6) ->
    {
        element(1, Node),
        element(2, Node),
        element(3, Node),
        element(4, Node),
        element(5, Node),
        element(6, Node),
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none
    };
clear_from(Node, 7) ->
    {
        element(1, Node),
        element(2, Node),
        element(3, Node),
        element(4, Node),
        element(5, Node),
        element(6, Node),
        element(7, Node),
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none
    };
clear_from(Node, 8) ->
    {
        element(1, Node),
        element(2, Node),
        element(3, Node),
        element(4, Node),
        element(5, Node),
        element(6, Node),
        element(7, Node),
        element(8, Node),
        none,
        none,
        none,
        none,
        none,
        none,
        none,
        none
    };
clear_from(Node, 9) ->
    {
        element(1, Node),
        element(2, Node),
        element(3, Node),
        element(4, Node),
        element(5, Node),
        element(6, Node),
        element(7, Node),
        element(8, Node),
        element(9, Node),
        none,
        none,
        none,
        none,
        none,
        none,
        none
    };
clear_from(Node, 10) ->
    {
        element(1, Node),
        element(2, Node),
        element(3, Node),
        element(4, Node),
        element(5, Node),
        element(6, Node),
        element(7, Node),
        element(8, Node),
        element(9, Node),
        element(10, Node),
        none,
        none,
        none,
        none,
        none,
        none
    };
clear_from(Node, 11) ->
    {
        element(1, Node),
        element(2, Node),
        element(3, Node),
        element(4, Node),
        element(5, Node),
        element(6, Node),
        element(7, Node),
        element(8, Node),
        element(9, Node),
        element(10, Node),
        element(11, Node),
        none,
        none,
        none,
        none,
        none
    };
clear_from(Node, 12) ->
    {
        element(1, Node),
        element(2, Node),
        element(3, Node),
        element(4, Node),
        element(5, Node),
        element(6, Node),
        element(7, Node),
        element(8, Node),
        element(9, Node),
        element(10, Node),
        element(11, Node),
        element(12, Node),
        none,
        none,
        none,
        none
    };
clear_from(Node, 13) ->
    {
        element(1, Node),
        element(2, Node),
        element(3, Node),
        element(4, Node),
        element(5, Node),
        element(6, Node),
        element(7, Node),
        element(8, Node),
        element(9, Node),
        element(10, Node),
        element(11, Node),
        element(12, Node),
        element(13, Node),
        none,
        none,
        none
    };
clear_from(Node, 14) ->
    {
        element(1, Node),
        element(2, Node),
        element(3, Node),
        element(4, Node),
        element(5, Node),
        element(6, Node),
        element(7, Node),
        element(8, Node),
        element(9, Node),
        element(10, Node),
        element(11, Node),
        element(12, Node),
        element(13, Node),
        element(14, Node),
        none,
        none
    };
clear_from(Node, 15) ->
    {
        element(1, Node),
        element(2, Node),
        element(3, Node),
        element(4, Node),
        element(5, Node),
        element(6, Node),
        element(7, Node),
        element(8, Node),
        element(9, Node),
        element(10, Node),
        element(11, Node),
        element(12, Node),
        element(13, Node),
        element(14, Node),
        element(15, Node),
        none
    };
clear_from(Node, 16) ->
    Node.

-spec collect_contains(Index, Item, {Target, Found}) -> {cont | halt, {Target, Found}} when
    Index :: index(), Item :: item(), Target :: item(), Found :: boolean().
collect_contains(_Index, Target, {Target, false}) ->
    {halt, {Target, true}};
collect_contains(_Index, _Item, Acc = {_Target, false}) ->
    {cont, Acc}.

-spec collect_flatten(Index, Vec, VecAcc) -> VecAcc when
    Index :: index(), Vec :: t(Item | NestedVec), NestedVec :: t(), VecAcc :: t(Item), Item :: item().
collect_flatten(_Index, Vec = #markdown_vec{}, VecAcc = #markdown_vec{}) ->
    reduce(Vec, VecAcc, fun collect_flatten/3);
collect_flatten(_Index, Item, VecAcc = #markdown_vec{}) ->
    push(VecAcc, Item).

-spec collect_items_iterator(Index, Item, Items) -> Items when
    Index :: index(), Item :: item(), Items :: [Item].
collect_items_iterator(_Index, Item, Items) ->
    [Item | Items].

-spec collect_remove_first(Index, Item, {Target, VecAcc}) -> {cont | halt, {Target, VecAcc}} when
    Index :: index(), Item :: item(), Target :: item(), VecAcc :: t(Item | Target).
collect_remove_first(Index, Target, {Target, VecAcc1 = #markdown_vec{}}) ->
    {VecAcc2, Target} = take(VecAcc1, Index),
    {halt, {Target, VecAcc2}};
collect_remove_first(_Index, _Item, Acc = {_Target, _VecAcc = #markdown_vec{}}) ->
    {cont, Acc}.

-spec empty_items() -> tree().
empty_items() ->
    {0, none}.

-spec empty_tree() -> root().
empty_tree() ->
    ?EMPTY_TREE.

-spec foldl_iterator(Iterator, Function, AccIn) -> AccOut when
    Index :: index(),
    Item :: item(),
    Iterator :: iterator(Item),
    Function :: fun((Index, Item, AccIn) -> AccOut),
    AccIn :: dynamic(),
    AccOut :: dynamic().
foldl_iterator(Iterator, Function, Acc1) ->
    case next(Iterator) of
        none ->
            Acc1;
        {Index, Item, NextIterator} ->
            Acc2 = Function(Index, Item, Acc1),
            foldl_iterator(NextIterator, Function, Acc2)
    end.

-spec grow_items(Items, NewSize) -> NewItems when Items :: tree(), NewSize :: pos_integer(), NewItems :: tree().
grow_items({Bits1, Root1}, NewSize) ->
    Bits2 = root_bits_for_size(NewSize),
    {Bits2, grow_root(Bits1, Root1, Bits2)}.

-spec grow_root(Bits, Root, TargetBits) -> Root when
    Bits :: non_neg_integer(), TargetBits :: non_neg_integer(), Root :: root().
grow_root(Bits, none, Bits) ->
    empty_tree();
grow_root(Bits, Root, Bits) ->
    Root;
grow_root(Bits, Root, TargetBits) when Bits < TargetBits ->
    Parent = setelement(1, empty_tree(), Root),
    grow_root(Bits + ?SHIFT, Parent, TargetBits).

-spec indexed_entries(Vec) -> Entries when Vec :: t(Item), Item :: item(), Entries :: [{index(), Item}].
indexed_entries(Vec = #markdown_vec{}) ->
    reduce_right(Vec, [], fun(Index, Item, Entries) -> [{Index, Item} | Entries] end).

-spec insert_shift(Vec, Index, Item) -> Vec when Vec :: t(Item), Index :: index(), Item :: item().
insert_shift(Vec1 = #markdown_vec{size = Size}, Index, Item) ->
    LastItem = get(Vec1, Size - 1),
    Vec2 = push(Vec1, LastItem),
    Vec3 = shift_right(Vec2, Index, Size - 2),
    set(Vec3, Index, Item).

-spec iterator_internal(Vec, OrderFun) -> InternalIterator when
    Vec :: t(Item), Item :: item(), OrderFun :: order_func(Item), InternalIterator :: [{index(), Item}].
iterator_internal(Vec = #markdown_vec{}, OrderFun) when is_function(OrderFun, 4) ->
    lists:sort(
        fun({AIndex, AItem}, {BIndex, BItem}) ->
            OrderFun(AIndex, AItem, BIndex, BItem)
        end,
        indexed_entries(Vec)
    ).

-spec iterator_to_items(Iterator) -> Items when Iterator :: iterator(Item), Item :: item(), Items :: [Item].
iterator_to_items(Iterator = {{_, _}, #markdown_vec{}}) ->
    lists:reverse(foldl_iterator(Iterator, fun collect_items_iterator/3, [])).

-spec key_func_to_order_func(KeyFun) -> OrderFun when
    KeyFun :: key_func(Item), OrderFun :: order_func(Item), Item :: item().
key_func_to_order_func(KeyFun) when is_function(KeyFun, 2) ->
    OrderFun = fun(AIndex, AItem, BIndex, BItem) ->
        AKey = KeyFun(AIndex, AItem),
        BKey = KeyFun(BIndex, BItem),
        AKey =< BKey
    end,
    OrderFun.

-spec leaf_clear_from(Leaf, ElementIndex, Size) -> Leaf when
    Leaf :: leaf(Item), ElementIndex :: pos_integer(), Size :: non_neg_integer(), Item :: item().
leaf_clear_from(Leaf, ElementIndex, Size) when ElementIndex =< Size ->
    leaf_clear_from(setelement(ElementIndex, Leaf, none), ElementIndex + 1, Size);
leaf_clear_from(Leaf, ElementIndex, Size) when ElementIndex =:= Size + 1 ->
    Leaf.

-spec leaf_foldl(Leaf, Position, Start, Count, Function, AccIn) -> AccOut when
    Leaf :: leaf(Item),
    Position :: non_neg_integer(),
    Start :: index(),
    Count :: non_neg_integer(),
    Function :: fun((index(), Item, dynamic()) -> dynamic()),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
leaf_foldl(_Leaf, Count, _Start, Count, _Function, Acc) ->
    Acc;
leaf_foldl(Leaf, Position, Start, Count, Function, Acc1) when Position < Count ->
    {some, Item} = element(Position + 1, Leaf),
    Acc2 = Function(Start + Position, Item, Acc1),
    leaf_foldl(Leaf, Position + 1, Start, Count, Function, Acc2).

-spec leaf_foldl_while(Leaf, Position, Start, Count, Function, AccIn) -> {cont | halt, AccOut} when
    Leaf :: leaf(Item),
    Position :: non_neg_integer(),
    Start :: index(),
    Count :: non_neg_integer(),
    Function :: fun((index(), Item, dynamic()) -> {cont | halt, dynamic()}),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
leaf_foldl_while(_Leaf, Count, _Start, Count, _Function, Acc) ->
    {cont, Acc};
leaf_foldl_while(Leaf, Position, Start, Count, Function, Acc1) when Position < Count ->
    {some, Item} = element(Position + 1, Leaf),
    case Function(Start + Position, Item, Acc1) of
        {cont, Acc2} ->
            leaf_foldl_while(Leaf, Position + 1, Start, Count, Function, Acc2);
        {halt, Acc2} ->
            {halt, Acc2}
    end.

-spec leaf_foldr(Leaf, Position, Start, Function, AccIn) -> AccOut when
    Leaf :: leaf(Item),
    Position :: integer(),
    Start :: index(),
    Function :: fun((index(), Item, dynamic()) -> dynamic()),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
leaf_foldr(_Leaf, -1, _Start, _Function, Acc) ->
    Acc;
leaf_foldr(Leaf, Position, Start, Function, Acc1) when Position >= 0 ->
    {some, Item} = element(Position + 1, Leaf),
    Acc2 = Function(Start + Position, Item, Acc1),
    leaf_foldr(Leaf, Position - 1, Start, Function, Acc2).

-spec leaf_foldr_while(Leaf, Position, Start, Function, AccIn) -> {cont | halt, AccOut} when
    Leaf :: leaf(Item),
    Position :: integer(),
    Start :: index(),
    Function :: fun((index(), Item, dynamic()) -> {cont | halt, dynamic()}),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
leaf_foldr_while(_Leaf, -1, _Start, _Function, Acc) ->
    {cont, Acc};
leaf_foldr_while(Leaf, Position, Start, Function, Acc1) when Position >= 0 ->
    {some, Item} = element(Position + 1, Leaf),
    case Function(Start + Position, Item, Acc1) of
        {cont, Acc2} ->
            leaf_foldr_while(Leaf, Position - 1, Start, Function, Acc2);
        {halt, Acc2} ->
            {halt, Acc2}
    end.

-spec leaf_shift_left_one(Left, Right) -> Leaf when
    Left :: leaf(Item), Right :: leaf(Item), Leaf :: leaf(Item), Item :: item().
leaf_shift_left_one(Left, Right) ->
    {
        element(2, Left),
        element(3, Left),
        element(4, Left),
        element(5, Left),
        element(6, Left),
        element(7, Left),
        element(8, Left),
        element(9, Left),
        element(10, Left),
        element(11, Left),
        element(12, Left),
        element(13, Left),
        element(14, Left),
        element(15, Left),
        element(16, Left),
        element(1, Right)
    }.

-spec leaf_shift_right_one(Left, Right) -> Leaf when
    Left :: leaf(Item), Right :: leaf(Item), Leaf :: leaf(Item), Item :: item().
leaf_shift_right_one(Left, Right) ->
    {
        element(16, Left),
        element(1, Right),
        element(2, Right),
        element(3, Right),
        element(4, Right),
        element(5, Right),
        element(6, Right),
        element(7, Right),
        element(8, Right),
        element(9, Right),
        element(10, Right),
        element(11, Right),
        element(12, Right),
        element(13, Right),
        element(14, Right),
        element(15, Right)
    }.

-spec leaf_to_list(Leaf, Count, AccIn) -> AccOut when
    Leaf :: leaf(Item), Count :: non_neg_integer(), AccIn :: [Item], AccOut :: [Item], Item :: item().
leaf_to_list(_Leaf, 0, Acc) ->
    Acc;
leaf_to_list(Leaf, Count, Acc) when Count > 0 ->
    {some, Item} = element(Count, Leaf),
    leaf_to_list(Leaf, Count - 1, [Item | Acc]).

-spec min_int(A, B) -> Min when A :: integer(), B :: integer(), Min :: integer().
min_int(A, B) when A =< B ->
    A;
min_int(_A, B) ->
    B.

-spec put_leaf_entry(Entry, Leaf, Position, Leaves) -> {Leaf, Position, Leaves} when
    Entry :: entry(Item),
    Leaf :: leaf(Item),
    Position :: non_neg_integer(),
    Leaves :: [root(Item)],
    Item :: item().
put_leaf_entry(Entry, Leaf, ?MASK, Leaves) ->
    {empty_tree(), 0, [setelement(?LEAFSIZE, Leaf, Entry) | Leaves]};
put_leaf_entry(Entry, Leaf, Position, Leaves) when Position >= 0 andalso Position < ?MASK ->
    {setelement(Position + 1, Leaf, Entry), Position + 1, Leaves}.

-spec range_to_leaves(Items, Start, Count, Leaf, Position, Leaves) -> {Leaf, Position, Leaves} when
    Items :: tree(Item),
    Start :: index(),
    Count :: non_neg_integer(),
    Leaf :: leaf(Item),
    Position :: non_neg_integer(),
    Leaves :: [root(Item)],
    Item :: item().
range_to_leaves(_Items, _Start, 0, Leaf, Position, Leaves) ->
    {Leaf, Position, Leaves};
range_to_leaves(Items, Start, Count, _Leaf, 0, Leaves) when (Start band ?MASK) =:= 0 andalso Count >= ?LEAFSIZE ->
    SourceLeaf = tree_get_leaf(Items, Start),
    range_to_leaves(Items, Start + ?LEAFSIZE, Count - ?LEAFSIZE, empty_tree(), 0, [SourceLeaf | Leaves]);
range_to_leaves(Items, Start, Count, _Leaf, 0, Leaves) when
    (Start band ?MASK) =:= 1 andalso Count >= ?LEAFSIZE
->
    range_to_leaves_shift_left_one(Items, Start, Count, Leaves);
range_to_leaves(Items, Start, Count, _Leaf, 0, Leaves) when
    (Start band ?MASK) =:= ?MASK andalso Count >= ?LEAFSIZE
->
    range_to_leaves_shift_right_one(Items, Start, Count, Leaves);
range_to_leaves(Items, Start, Count, Leaf1, Position1, Leaves1) ->
    SourceLeaf = tree_get_leaf(Items, Start),
    SourcePosition = Start band ?MASK,
    CopyCount = min_int(Count, min_int(?LEAFSIZE - Position1, ?LEAFSIZE - SourcePosition)),
    {Leaf2, Position2, Leaves2} = copy_leaf_entries(SourceLeaf, SourcePosition, CopyCount, Leaf1, Position1, Leaves1),
    range_to_leaves(Items, Start + CopyCount, Count - CopyCount, Leaf2, Position2, Leaves2).

-spec range_to_leaves_shift_left_one(Items, Start, Count, Leaves) -> {Leaf, Position, LeavesOut} when
    Items :: tree(Item),
    Start :: index(),
    Count :: non_neg_integer(),
    Leaves :: [root(Item)],
    Leaf :: leaf(Item),
    Position :: non_neg_integer(),
    LeavesOut :: [root(Item)],
    Item :: item().
range_to_leaves_shift_left_one(Items, Start, Count, Leaves1) ->
    FullLeafCount = Count bsr ?SHIFT,
    Consumed = FullLeafCount bsl ?SHIFT,
    Leaves2 = shift_left_one_leaves(Items, Start bsr ?SHIFT, FullLeafCount, Leaves1),
    range_to_leaves(Items, Start + Consumed, Count - Consumed, empty_tree(), 0, Leaves2).

-spec range_to_leaves_shift_right_one(Items, Start, Count, Leaves) -> {Leaf, Position, LeavesOut} when
    Items :: tree(Item),
    Start :: index(),
    Count :: non_neg_integer(),
    Leaves :: [root(Item)],
    Leaf :: leaf(Item),
    Position :: non_neg_integer(),
    LeavesOut :: [root(Item)],
    Item :: item().
range_to_leaves_shift_right_one(Items, Start, Count, Leaves1) ->
    FullLeafCount = Count bsr ?SHIFT,
    Consumed = FullLeafCount bsl ?SHIFT,
    Leaves2 = shift_right_one_leaves(Items, Start bsr ?SHIFT, FullLeafCount, Leaves1),
    range_to_leaves(Items, Start + Consumed, Count - Consumed, empty_tree(), 0, Leaves2).

-spec copy_leaf_entries(SourceLeaf, SourcePosition, Count, Leaf, Position, Leaves) -> {Leaf, Position, Leaves} when
    SourceLeaf :: leaf(Item),
    SourcePosition :: non_neg_integer(),
    Count :: non_neg_integer(),
    Leaf :: leaf(Item),
    Position :: non_neg_integer(),
    Leaves :: [root(Item)],
    Item :: item().
copy_leaf_entries(_SourceLeaf, _SourcePosition, 0, Leaf, Position, Leaves) ->
    {Leaf, Position, Leaves};
copy_leaf_entries(SourceLeaf, SourcePosition, Count, Leaf1, Position1, Leaves1) when
    Count >= 8 andalso SourcePosition + 8 =< ?LEAFSIZE andalso Position1 + 8 =< ?LEAFSIZE
->
    Leaf2 = setelement(Position1 + 1, Leaf1, element(SourcePosition + 1, SourceLeaf)),
    Leaf3 = setelement(Position1 + 2, Leaf2, element(SourcePosition + 2, SourceLeaf)),
    Leaf4 = setelement(Position1 + 3, Leaf3, element(SourcePosition + 3, SourceLeaf)),
    Leaf5 = setelement(Position1 + 4, Leaf4, element(SourcePosition + 4, SourceLeaf)),
    Leaf6 = setelement(Position1 + 5, Leaf5, element(SourcePosition + 5, SourceLeaf)),
    Leaf7 = setelement(Position1 + 6, Leaf6, element(SourcePosition + 6, SourceLeaf)),
    Leaf8 = setelement(Position1 + 7, Leaf7, element(SourcePosition + 7, SourceLeaf)),
    Leaf9 = setelement(Position1 + 8, Leaf8, element(SourcePosition + 8, SourceLeaf)),
    case Position1 + 8 of
        ?LEAFSIZE ->
            copy_leaf_entries(SourceLeaf, SourcePosition + 8, Count - 8, empty_tree(), 0, [Leaf9 | Leaves1]);
        Position2 ->
            copy_leaf_entries(SourceLeaf, SourcePosition + 8, Count - 8, Leaf9, Position2, Leaves1)
    end;
copy_leaf_entries(SourceLeaf, SourcePosition, Count, Leaf1, Position1, Leaves1) when
    Count >= 4 andalso SourcePosition + 4 =< ?LEAFSIZE andalso Position1 + 4 =< ?LEAFSIZE
->
    Leaf2 = setelement(Position1 + 1, Leaf1, element(SourcePosition + 1, SourceLeaf)),
    Leaf3 = setelement(Position1 + 2, Leaf2, element(SourcePosition + 2, SourceLeaf)),
    Leaf4 = setelement(Position1 + 3, Leaf3, element(SourcePosition + 3, SourceLeaf)),
    Leaf5 = setelement(Position1 + 4, Leaf4, element(SourcePosition + 4, SourceLeaf)),
    case Position1 + 4 of
        ?LEAFSIZE ->
            copy_leaf_entries(SourceLeaf, SourcePosition + 4, Count - 4, empty_tree(), 0, [Leaf5 | Leaves1]);
        Position2 ->
            copy_leaf_entries(SourceLeaf, SourcePosition + 4, Count - 4, Leaf5, Position2, Leaves1)
    end;
copy_leaf_entries(SourceLeaf, SourcePosition, Count, Leaf1, Position1, Leaves1) when Count > 0 ->
    Entry = element(SourcePosition + 1, SourceLeaf),
    {Leaf2, Position2, Leaves2} = put_leaf_entry(Entry, Leaf1, Position1, Leaves1),
    copy_leaf_entries(SourceLeaf, SourcePosition + 1, Count - 1, Leaf2, Position2, Leaves2).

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
            AccOut = Function(Index, Item, AccIn),
            reduce_iterator(NextIterator, AccOut, Function)
    end.

-spec reduce_right_iterator(Entries, AccIn, Function) -> AccOut when
    Entries :: [{Index, Item}],
    Index :: index(),
    Item :: item(),
    AccIn :: dynamic(),
    Function :: reduce_func(Item, AccIn, AccOut),
    AccOut :: dynamic().
reduce_right_iterator([{Index, Item} | Entries], AccIn, Function) ->
    AccOut = Function(Index, Item, AccIn),
    reduce_right_iterator(Entries, AccOut, Function);
reduce_right_iterator([], AccIn, _Function) ->
    AccIn.

-spec reduce_right_iterator(Iterator, AccIn, Function, Entries) -> AccOut when
    Iterator :: iterator(Item),
    Item :: item(),
    AccIn :: dynamic(),
    Function :: reduce_func(Item, AccIn, AccOut),
    AccOut :: dynamic(),
    Entries :: [{Index, Item}],
    Index :: index().
reduce_right_iterator(Iterator, AccIn, Function, Entries) ->
    case next(Iterator) of
        none ->
            reduce_right_iterator(Entries, AccIn, Function);
        {Index, Item, NextIterator} ->
            reduce_right_iterator(NextIterator, AccIn, Function, [{Index, Item} | Entries])
    end.

-spec reduce_right_while_iterator(Entries, AccIn, Function) -> AccOut when
    Entries :: [{Index, Item}],
    Index :: index(),
    Item :: item(),
    AccIn :: dynamic(),
    Function :: reduce_while_func(Item, AccIn, AccOut),
    AccOut :: dynamic().
reduce_right_while_iterator([{Index, Item} | Entries], AccIn, Function) ->
    case Function(Index, Item, AccIn) of
        {cont, AccOut} ->
            reduce_right_while_iterator(Entries, AccOut, Function);
        {halt, AccOut} ->
            AccOut
    end;
reduce_right_while_iterator([], AccIn, _Function) ->
    AccIn.

-spec reduce_right_while_iterator(Iterator, AccIn, Function, Entries) -> AccOut when
    Iterator :: iterator(Item),
    Item :: item(),
    AccIn :: dynamic(),
    Function :: reduce_while_func(Item, AccIn, AccOut),
    AccOut :: dynamic(),
    Entries :: [{Index, Item}],
    Index :: index().
reduce_right_while_iterator(Iterator, AccIn, Function, Entries) ->
    case next(Iterator) of
        none ->
            reduce_right_while_iterator(Entries, AccIn, Function);
        {Index, Item, NextIterator} ->
            reduce_right_while_iterator(NextIterator, AccIn, Function, [{Index, Item} | Entries])
    end.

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

-spec range_to_vec(Vec, Start, Count) -> RangeVec when
    Vec :: t(Item), Start :: index(), Count :: non_neg_integer(), RangeVec :: t(Item), Item :: item().
range_to_vec(_Vec = #markdown_vec{}, _Start, 0) ->
    new();
range_to_vec(Vec = #markdown_vec{size = Count}, 0, Count) ->
    Vec;
range_to_vec(Vec = #markdown_vec{}, Start, Count) ->
    segments_to_vec(Vec, [{range, Start, Count}], Count).

-spec root_bits_for_size(Size) -> Bits when Size :: non_neg_integer(), Bits :: non_neg_integer().
root_bits_for_size(0) ->
    0;
root_bits_for_size(Size) when Size > 0 andalso Size =< 16 ->
    0;
root_bits_for_size(Size) when Size > 0 andalso Size =< 256 ->
    4;
root_bits_for_size(Size) when Size > 0 andalso Size =< 4096 ->
    8;
root_bits_for_size(Size) when Size > 0 andalso Size =< 65536 ->
    12;
root_bits_for_size(Size) when Size > 0 andalso Size =< 1048576 ->
    16;
root_bits_for_size(Size) when Size > 1048576 ->
    root_bits_for_index(Size - 1, 16).

-spec root_bits_for_index(Index, Bits) -> Bits when
    Index :: non_neg_integer(), Bits :: non_neg_integer().
root_bits_for_index(Index, Bits) when Index < (1 bsl (Bits + ?SHIFT)) ->
    Bits;
root_bits_for_index(Index, Bits) ->
    root_bits_for_index(Index, Bits + ?SHIFT).

-spec shrink_root(Root, Bits, TargetBits) -> Root when
    Root :: root(Item), Bits :: non_neg_integer(), TargetBits :: non_neg_integer(), Item :: item().
shrink_root(Root, Bits, Bits) ->
    Root;
shrink_root(Root, Bits, TargetBits) when Bits > TargetBits ->
    shrink_root(element(1, Root), Bits - ?SHIFT, TargetBits).

-spec shift_left_one_leaves(Items, LeafIndex, Count, LeavesIn) -> LeavesOut when
    Items :: tree(Item),
    LeafIndex :: index(),
    Count :: non_neg_integer(),
    LeavesIn :: [root(Item)],
    LeavesOut :: [root(Item)],
    Item :: item().
shift_left_one_leaves(_Items, _LeafIndex, 0, Leaves) ->
    Leaves;
shift_left_one_leaves(Items, LeafIndex, Count, Leaves) when Count > 0 ->
    Left = tree_get_leaf(Items, LeafIndex bsl ?SHIFT),
    shift_left_one_leaves_loop(Items, LeafIndex + 1, Count, Left, Leaves).

-spec shift_left_one_leaves_loop(Items, LeafIndex, Count, Left, LeavesIn) -> LeavesOut when
    Items :: tree(Item),
    LeafIndex :: index(),
    Count :: non_neg_integer(),
    Left :: leaf(Item),
    LeavesIn :: [root(Item)],
    LeavesOut :: [root(Item)],
    Item :: item().
shift_left_one_leaves_loop(_Items, _LeafIndex, 0, _Left, Leaves) ->
    Leaves;
shift_left_one_leaves_loop(Items, LeafIndex, Count, Left0, Leaves) when Count >= 8 ->
    Right1 = tree_get_leaf(Items, LeafIndex bsl ?SHIFT),
    Leaf1 = leaf_shift_left_one(Left0, Right1),
    Right2 = tree_get_leaf(Items, (LeafIndex + 1) bsl ?SHIFT),
    Leaf2 = leaf_shift_left_one(Right1, Right2),
    Right3 = tree_get_leaf(Items, (LeafIndex + 2) bsl ?SHIFT),
    Leaf3 = leaf_shift_left_one(Right2, Right3),
    Right4 = tree_get_leaf(Items, (LeafIndex + 3) bsl ?SHIFT),
    Leaf4 = leaf_shift_left_one(Right3, Right4),
    Right5 = tree_get_leaf(Items, (LeafIndex + 4) bsl ?SHIFT),
    Leaf5 = leaf_shift_left_one(Right4, Right5),
    Right6 = tree_get_leaf(Items, (LeafIndex + 5) bsl ?SHIFT),
    Leaf6 = leaf_shift_left_one(Right5, Right6),
    Right7 = tree_get_leaf(Items, (LeafIndex + 6) bsl ?SHIFT),
    Leaf7 = leaf_shift_left_one(Right6, Right7),
    Right8 = tree_get_leaf(Items, (LeafIndex + 7) bsl ?SHIFT),
    Leaf8 = leaf_shift_left_one(Right7, Right8),
    shift_left_one_leaves_loop(Items, LeafIndex + 8, Count - 8, Right8, [
        Leaf8, Leaf7, Leaf6, Leaf5, Leaf4, Leaf3, Leaf2, Leaf1 | Leaves
    ]);
shift_left_one_leaves_loop(Items, LeafIndex, Count, Left0, Leaves) when Count >= 4 ->
    Right1 = tree_get_leaf(Items, LeafIndex bsl ?SHIFT),
    Leaf1 = leaf_shift_left_one(Left0, Right1),
    Right2 = tree_get_leaf(Items, (LeafIndex + 1) bsl ?SHIFT),
    Leaf2 = leaf_shift_left_one(Right1, Right2),
    Right3 = tree_get_leaf(Items, (LeafIndex + 2) bsl ?SHIFT),
    Leaf3 = leaf_shift_left_one(Right2, Right3),
    Right4 = tree_get_leaf(Items, (LeafIndex + 3) bsl ?SHIFT),
    Leaf4 = leaf_shift_left_one(Right3, Right4),
    shift_left_one_leaves_loop(Items, LeafIndex + 4, Count - 4, Right4, [Leaf4, Leaf3, Leaf2, Leaf1 | Leaves]);
shift_left_one_leaves_loop(Items, LeafIndex, Count, Left, Leaves) when Count > 0 ->
    Right = tree_get_leaf(Items, LeafIndex bsl ?SHIFT),
    shift_left_one_leaves_loop(Items, LeafIndex + 1, Count - 1, Right, [leaf_shift_left_one(Left, Right) | Leaves]).

-spec shift_right_one_leaves(Items, LeafIndex, Count, LeavesIn) -> LeavesOut when
    Items :: tree(Item),
    LeafIndex :: index(),
    Count :: non_neg_integer(),
    LeavesIn :: [root(Item)],
    LeavesOut :: [root(Item)],
    Item :: item().
shift_right_one_leaves(_Items, _LeafIndex, 0, Leaves) ->
    Leaves;
shift_right_one_leaves(Items, LeafIndex, Count, Leaves) when Count > 0 ->
    Left = tree_get_leaf(Items, LeafIndex bsl ?SHIFT),
    shift_right_one_leaves_loop(Items, LeafIndex + 1, Count, Left, Leaves).

-spec shift_right_one_leaves_loop(Items, LeafIndex, Count, Left, LeavesIn) -> LeavesOut when
    Items :: tree(Item),
    LeafIndex :: index(),
    Count :: non_neg_integer(),
    Left :: leaf(Item),
    LeavesIn :: [root(Item)],
    LeavesOut :: [root(Item)],
    Item :: item().
shift_right_one_leaves_loop(_Items, _LeafIndex, 0, _Left, Leaves) ->
    Leaves;
shift_right_one_leaves_loop(Items, LeafIndex, Count, Left0, Leaves) when Count >= 8 ->
    Right1 = tree_get_leaf(Items, LeafIndex bsl ?SHIFT),
    Leaf1 = leaf_shift_right_one(Left0, Right1),
    Right2 = tree_get_leaf(Items, (LeafIndex + 1) bsl ?SHIFT),
    Leaf2 = leaf_shift_right_one(Right1, Right2),
    Right3 = tree_get_leaf(Items, (LeafIndex + 2) bsl ?SHIFT),
    Leaf3 = leaf_shift_right_one(Right2, Right3),
    Right4 = tree_get_leaf(Items, (LeafIndex + 3) bsl ?SHIFT),
    Leaf4 = leaf_shift_right_one(Right3, Right4),
    Right5 = tree_get_leaf(Items, (LeafIndex + 4) bsl ?SHIFT),
    Leaf5 = leaf_shift_right_one(Right4, Right5),
    Right6 = tree_get_leaf(Items, (LeafIndex + 5) bsl ?SHIFT),
    Leaf6 = leaf_shift_right_one(Right5, Right6),
    Right7 = tree_get_leaf(Items, (LeafIndex + 6) bsl ?SHIFT),
    Leaf7 = leaf_shift_right_one(Right6, Right7),
    Right8 = tree_get_leaf(Items, (LeafIndex + 7) bsl ?SHIFT),
    Leaf8 = leaf_shift_right_one(Right7, Right8),
    shift_right_one_leaves_loop(Items, LeafIndex + 8, Count - 8, Right8, [
        Leaf8, Leaf7, Leaf6, Leaf5, Leaf4, Leaf3, Leaf2, Leaf1 | Leaves
    ]);
shift_right_one_leaves_loop(Items, LeafIndex, Count, Left0, Leaves) when Count >= 4 ->
    Right1 = tree_get_leaf(Items, LeafIndex bsl ?SHIFT),
    Leaf1 = leaf_shift_right_one(Left0, Right1),
    Right2 = tree_get_leaf(Items, (LeafIndex + 1) bsl ?SHIFT),
    Leaf2 = leaf_shift_right_one(Right1, Right2),
    Right3 = tree_get_leaf(Items, (LeafIndex + 2) bsl ?SHIFT),
    Leaf3 = leaf_shift_right_one(Right2, Right3),
    Right4 = tree_get_leaf(Items, (LeafIndex + 3) bsl ?SHIFT),
    Leaf4 = leaf_shift_right_one(Right3, Right4),
    shift_right_one_leaves_loop(Items, LeafIndex + 4, Count - 4, Right4, [Leaf4, Leaf3, Leaf2, Leaf1 | Leaves]);
shift_right_one_leaves_loop(Items, LeafIndex, Count, Left, Leaves) when Count > 0 ->
    Right = tree_get_leaf(Items, LeafIndex bsl ?SHIFT),
    shift_right_one_leaves_loop(Items, LeafIndex + 1, Count - 1, Right, [leaf_shift_right_one(Left, Right) | Leaves]).

-spec source_ranges_to_leaves(Ranges) -> Leaves when
    Ranges :: [{tree(Item), index(), non_neg_integer()}], Leaves :: [root(Item)], Item :: item().
source_ranges_to_leaves(Ranges) ->
    {Leaf, Position, Leaves} = source_ranges_to_leaves(Ranges, empty_tree(), 0, []),
    case Position of
        0 ->
            lists:reverse(Leaves);
        _ ->
            lists:reverse([Leaf | Leaves])
    end.

-spec source_ranges_to_leaves(Ranges, Leaf, Position, Leaves) -> {Leaf, Position, Leaves} when
    Ranges :: [{tree(Item), index(), non_neg_integer()}],
    Leaf :: leaf(Item),
    Position :: non_neg_integer(),
    Leaves :: [root(Item)],
    Item :: item().
source_ranges_to_leaves([], Leaf, Position, Leaves) ->
    {Leaf, Position, Leaves};
source_ranges_to_leaves([{Items, Start, Count} | Ranges], Leaf1, Position1, Leaves1) ->
    {Leaf2, Position2, Leaves2} = range_to_leaves(Items, Start, Count, Leaf1, Position1, Leaves1),
    source_ranges_to_leaves(Ranges, Leaf2, Position2, Leaves2).

-spec segments_to_vec(Vec, Segments, Size) -> NewVec when
    Vec :: t(Item),
    Segments :: [segment(Item)],
    Size :: non_neg_integer(),
    NewVec :: t(Item),
    Item :: item().
segments_to_vec(_Vec = #markdown_vec{}, _Segments, 0) ->
    new();
segments_to_vec(#markdown_vec{items = Items}, Segments, Size) when Size > 0 ->
    Leaves = segments_to_leaves(Items, Segments),
    Bits = root_bits_for_size(Size),
    Root = build_root(Leaves, 0, Bits),
    #markdown_vec{items = {Bits, Root}, size = Size}.

-spec segments_to_leaves(Items, Segments) -> Leaves when
    Items :: tree(Item), Segments :: [segment(Item)], Leaves :: [root(Item)], Item :: item().
segments_to_leaves(Items, Segments) ->
    {Leaf, Position, Leaves} = segments_to_leaves(Items, Segments, empty_tree(), 0, []),
    case Position of
        0 ->
            lists:reverse(Leaves);
        _ ->
            lists:reverse([Leaf | Leaves])
    end.

-spec segments_to_leaves(Items, Segments, Leaf, Position, Leaves) -> {Leaf, Position, Leaves} when
    Items :: tree(Item),
    Segments :: [segment(Item)],
    Leaf :: leaf(Item),
    Position :: non_neg_integer(),
    Leaves :: [root(Item)],
    Item :: item().
segments_to_leaves(_Items, [], Leaf, Position, Leaves) ->
    {Leaf, Position, Leaves};
segments_to_leaves(Items, [{range, _Start, 0} | Segments], Leaf, Position, Leaves) ->
    segments_to_leaves(Items, Segments, Leaf, Position, Leaves);
segments_to_leaves(Items, [{range, Start, Count} | Segments], Leaf1, Position1, Leaves1) ->
    {Leaf2, Position2, Leaves2} = range_to_leaves(Items, Start, Count, Leaf1, Position1, Leaves1),
    segments_to_leaves(Items, Segments, Leaf2, Position2, Leaves2);
segments_to_leaves(Items, [{item, Item} | Segments], Leaf1, Position1, Leaves1) ->
    {Leaf2, Position2, Leaves2} = put_leaf_entry({some, Item}, Leaf1, Position1, Leaves1),
    segments_to_leaves(Items, Segments, Leaf2, Position2, Leaves2).

-spec shift_left(Vec, Index, End) -> Vec when Vec :: t(Item), Index :: index(), End :: integer(), Item :: item().
shift_left(Vec, Index, End) when Index =< End ->
    shift_left(set(Vec, Index - 1, get(Vec, Index)), Index + 1, End);
shift_left(Vec, Index, End) when Index =:= End + 1 ->
    Vec.

-spec shift_right(Vec, Index, Current) -> Vec when
    Vec :: t(Item), Index :: index(), Current :: integer(), Item :: item().
shift_right(Vec, Index, Current) when Current >= Index ->
    shift_right(set(Vec, Current + 1, get(Vec, Current)), Index, Current - 1);
shift_right(Vec, Index, Current) when Current < Index ->
    Vec.

-spec subtree_capacity(Bits) -> Capacity when Bits :: non_neg_integer(), Capacity :: pos_integer().
subtree_capacity(Bits) ->
    1 bsl (Bits + ?SHIFT).

-spec take_children(Nodes, Position, Node) -> {Node, Rest} when
    Nodes :: [root(Item)],
    Position :: non_neg_integer(),
    Node :: root(Item),
    Rest :: [root(Item)],
    Item :: item().
take_children(Rest, ?LEAFSIZE, Node) ->
    {Node, Rest};
take_children([], _Position, Node) ->
    {Node, []};
take_children([Child | Rest], Position, Node1) ->
    Node2 = setelement(Position + 1, Node1, Child),
    take_children(Rest, Position + 1, Node2).

-spec take_leaf(List, Position, Leaf) -> {Leaf, Rest} when
    List :: [Item], Item :: item(), Position :: non_neg_integer(), Leaf :: leaf(Item), Rest :: [Item].
take_leaf(Rest, ?LEAFSIZE, Leaf) ->
    {Leaf, Rest};
take_leaf([], _Position, Leaf) ->
    {Leaf, []};
take_leaf([Item | Rest], Position, Leaf1) ->
    Leaf2 = setelement(Position + 1, Leaf1, {some, Item}),
    take_leaf(Rest, Position + 1, Leaf2).

-spec take_shift(Vec, Index) -> {Vec, Item} when Vec :: t(Item), Index :: index(), Item :: item().
take_shift(Vec1 = #markdown_vec{size = Size}, Index) ->
    Item = get(Vec1, Index),
    Vec2 = shift_left(Vec1, Index + 1, Size - 1),
    {truncate(Vec2, Size - 1), Item}.

-spec tree_foldl(Root, Bits, Size, Function, AccIn) -> AccOut when
    Root :: root(),
    Bits :: non_neg_integer(),
    Size :: non_neg_integer(),
    Function :: fun((index(), Item, dynamic()) -> dynamic()),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
tree_foldl(_Root, _Bits, 0, _Function, Acc) ->
    Acc;
tree_foldl(Root, Bits, Size, Function, Acc) ->
    tree_foldl_node(Root, Bits, 0, Size, Function, Acc).

-spec tree_foldl_children(Node, Bits, Start, Count, ChildIndex, ChildCapacity, Function, AccIn) -> AccOut when
    Node :: root(Item),
    Bits :: pos_integer(),
    Start :: index(),
    Count :: non_neg_integer(),
    ChildIndex :: non_neg_integer(),
    ChildCapacity :: pos_integer(),
    Function :: fun((index(), Item, dynamic()) -> dynamic()),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
tree_foldl_children(_Node, _Bits, _Start, 0, _ChildIndex, _ChildCapacity, _Function, Acc) ->
    Acc;
tree_foldl_children(Node, Bits, Start, Count, ChildIndex, ChildCapacity, Function, Acc1) when Count > 0 ->
    ChildCount = min_int(Count, ChildCapacity),
    Child = element(ChildIndex + 1, Node),
    Acc2 = tree_foldl_node(Child, Bits - ?SHIFT, Start, ChildCount, Function, Acc1),
    tree_foldl_children(
        Node, Bits, Start + ChildCapacity, Count - ChildCount, ChildIndex + 1, ChildCapacity, Function, Acc2
    ).

-spec tree_foldl_node(Node, Bits, Start, Count, Function, AccIn) -> AccOut when
    Node :: root(Item),
    Bits :: non_neg_integer(),
    Start :: index(),
    Count :: non_neg_integer(),
    Function :: fun((index(), Item, dynamic()) -> dynamic()),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
tree_foldl_node(_Node, _Bits, _Start, 0, _Function, Acc) ->
    Acc;
tree_foldl_node(Leaf, 0, Start, Count, Function, Acc) ->
    leaf_foldl(Leaf, 0, Start, Count, Function, Acc);
tree_foldl_node(Node, Bits, Start, Count, Function, Acc) when Bits > 0 ->
    ChildCapacity = 1 bsl Bits,
    tree_foldl_children(Node, Bits, Start, Count, 0, ChildCapacity, Function, Acc).

-spec tree_foldl_while(Root, Bits, Size, Function, AccIn) -> {cont | halt, AccOut} when
    Root :: root(),
    Bits :: non_neg_integer(),
    Size :: non_neg_integer(),
    Function :: fun((index(), Item, dynamic()) -> {cont | halt, dynamic()}),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
tree_foldl_while(_Root, _Bits, 0, _Function, Acc) ->
    {cont, Acc};
tree_foldl_while(Root, Bits, Size, Function, Acc) ->
    tree_foldl_while_node(Root, Bits, 0, Size, Function, Acc).

-spec tree_foldl_while_children(Node, Bits, Start, Count, ChildIndex, ChildCapacity, Function, AccIn) ->
    {cont | halt, AccOut}
when
    Node :: root(Item),
    Bits :: pos_integer(),
    Start :: index(),
    Count :: non_neg_integer(),
    ChildIndex :: non_neg_integer(),
    ChildCapacity :: pos_integer(),
    Function :: fun((index(), Item, dynamic()) -> {cont | halt, dynamic()}),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
tree_foldl_while_children(_Node, _Bits, _Start, 0, _ChildIndex, _ChildCapacity, _Function, Acc) ->
    {cont, Acc};
tree_foldl_while_children(Node, Bits, Start, Count, ChildIndex, ChildCapacity, Function, Acc1) when Count > 0 ->
    ChildCount = min_int(Count, ChildCapacity),
    Child = element(ChildIndex + 1, Node),
    case tree_foldl_while_node(Child, Bits - ?SHIFT, Start, ChildCount, Function, Acc1) of
        {cont, Acc2} ->
            tree_foldl_while_children(
                Node,
                Bits,
                Start + ChildCapacity,
                Count - ChildCount,
                ChildIndex + 1,
                ChildCapacity,
                Function,
                Acc2
            );
        {halt, Acc2} ->
            {halt, Acc2}
    end.

-spec tree_foldl_while_node(Node, Bits, Start, Count, Function, AccIn) -> {cont | halt, AccOut} when
    Node :: root(Item),
    Bits :: non_neg_integer(),
    Start :: index(),
    Count :: non_neg_integer(),
    Function :: fun((index(), Item, dynamic()) -> {cont | halt, dynamic()}),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
tree_foldl_while_node(_Node, _Bits, _Start, 0, _Function, Acc) ->
    {cont, Acc};
tree_foldl_while_node(Leaf, 0, Start, Count, Function, Acc) ->
    leaf_foldl_while(Leaf, 0, Start, Count, Function, Acc);
tree_foldl_while_node(Node, Bits, Start, Count, Function, Acc) when Bits > 0 ->
    ChildCapacity = 1 bsl Bits,
    tree_foldl_while_children(Node, Bits, Start, Count, 0, ChildCapacity, Function, Acc).

-spec tree_foldr(Root, Bits, Size, Function, AccIn) -> AccOut when
    Root :: root(),
    Bits :: non_neg_integer(),
    Size :: non_neg_integer(),
    Function :: fun((index(), Item, dynamic()) -> dynamic()),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
tree_foldr(_Root, _Bits, 0, _Function, Acc) ->
    Acc;
tree_foldr(Root, Bits, Size, Function, Acc) ->
    tree_foldr_node(Root, Bits, 0, Size, Function, Acc).

-spec tree_foldr_children(Node, Bits, Start, ChildIndex, ChildCount, ChildCapacity, Function, AccIn) -> AccOut when
    Node :: root(Item),
    Bits :: pos_integer(),
    Start :: index(),
    ChildIndex :: integer(),
    ChildCount :: pos_integer(),
    ChildCapacity :: pos_integer(),
    Function :: fun((index(), Item, dynamic()) -> dynamic()),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
tree_foldr_children(_Node, _Bits, _Start, ChildIndex, _ChildCount, _ChildCapacity, _Function, Acc) when
    ChildIndex < 0
->
    Acc;
tree_foldr_children(Node, Bits, Start, ChildIndex, ChildCount, ChildCapacity, Function, Acc1) when ChildIndex >= 0 ->
    ChildStart = Start + (ChildIndex * ChildCapacity),
    Child = element(ChildIndex + 1, Node),
    Acc2 = tree_foldr_node(Child, Bits - ?SHIFT, ChildStart, ChildCount, Function, Acc1),
    tree_foldr_children(Node, Bits, Start, ChildIndex - 1, ChildCapacity, ChildCapacity, Function, Acc2).

-spec tree_foldr_node(Node, Bits, Start, Count, Function, AccIn) -> AccOut when
    Node :: root(Item),
    Bits :: non_neg_integer(),
    Start :: index(),
    Count :: non_neg_integer(),
    Function :: fun((index(), Item, dynamic()) -> dynamic()),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
tree_foldr_node(Leaf, 0, Start, Count, Function, Acc) ->
    leaf_foldr(Leaf, Count - 1, Start, Function, Acc);
tree_foldr_node(Node, Bits, Start, Count, Function, Acc) when Bits > 0 ->
    ChildCapacity = 1 bsl Bits,
    LastIndex = Count - 1,
    LastChildIndex = LastIndex bsr Bits,
    LastChildCount = (LastIndex band (ChildCapacity - 1)) + 1,
    tree_foldr_children(Node, Bits, Start, LastChildIndex, LastChildCount, ChildCapacity, Function, Acc).

-spec tree_foldr_while(Root, Bits, Size, Function, AccIn) -> {cont | halt, AccOut} when
    Root :: root(),
    Bits :: non_neg_integer(),
    Size :: non_neg_integer(),
    Function :: fun((index(), Item, dynamic()) -> {cont | halt, dynamic()}),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
tree_foldr_while(_Root, _Bits, 0, _Function, Acc) ->
    {cont, Acc};
tree_foldr_while(Root, Bits, Size, Function, Acc) ->
    tree_foldr_while_node(Root, Bits, 0, Size, Function, Acc).

-spec tree_foldr_while_children(Node, Bits, Start, ChildIndex, ChildCount, ChildCapacity, Function, AccIn) ->
    {cont | halt, AccOut}
when
    Node :: root(Item),
    Bits :: pos_integer(),
    Start :: index(),
    ChildIndex :: integer(),
    ChildCount :: pos_integer(),
    ChildCapacity :: pos_integer(),
    Function :: fun((index(), Item, dynamic()) -> {cont | halt, dynamic()}),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
tree_foldr_while_children(_Node, _Bits, _Start, ChildIndex, _ChildCount, _ChildCapacity, _Function, Acc) when
    ChildIndex < 0
->
    {cont, Acc};
tree_foldr_while_children(Node, Bits, Start, ChildIndex, ChildCount, ChildCapacity, Function, Acc1) when
    ChildIndex >= 0
->
    ChildStart = Start + (ChildIndex * ChildCapacity),
    Child = element(ChildIndex + 1, Node),
    case tree_foldr_while_node(Child, Bits - ?SHIFT, ChildStart, ChildCount, Function, Acc1) of
        {cont, Acc2} ->
            tree_foldr_while_children(Node, Bits, Start, ChildIndex - 1, ChildCapacity, ChildCapacity, Function, Acc2);
        {halt, Acc2} ->
            {halt, Acc2}
    end.

-spec tree_foldr_while_node(Node, Bits, Start, Count, Function, AccIn) -> {cont | halt, AccOut} when
    Node :: root(Item),
    Bits :: non_neg_integer(),
    Start :: index(),
    Count :: non_neg_integer(),
    Function :: fun((index(), Item, dynamic()) -> {cont | halt, dynamic()}),
    AccIn :: dynamic(),
    AccOut :: dynamic(),
    Item :: item().
tree_foldr_while_node(Leaf, 0, Start, Count, Function, Acc) ->
    leaf_foldr_while(Leaf, Count - 1, Start, Function, Acc);
tree_foldr_while_node(Node, Bits, Start, Count, Function, Acc) when Bits > 0 ->
    ChildCapacity = 1 bsl Bits,
    LastIndex = Count - 1,
    LastChildIndex = LastIndex bsr Bits,
    LastChildCount = (LastIndex band (ChildCapacity - 1)) + 1,
    tree_foldr_while_children(Node, Bits, Start, LastChildIndex, LastChildCount, ChildCapacity, Function, Acc).

-spec tree_get(Items, Index) -> Entry when
    Items :: tree(), Index :: index(), Entry :: entry(Item), Item :: item().
tree_get({0, Root}, Index) ->
    element((Index band ?MASK) + 1, Root);
tree_get({4, Root}, Index) ->
    Child = element(((Index bsr 4) band ?MASK) + 1, Root),
    element((Index band ?MASK) + 1, Child);
tree_get({8, Root}, Index) ->
    Child1 = element(((Index bsr 8) band ?MASK) + 1, Root),
    Child2 = element(((Index bsr 4) band ?MASK) + 1, Child1),
    element((Index band ?MASK) + 1, Child2);
tree_get({12, Root}, Index) ->
    Child1 = element(((Index bsr 12) band ?MASK) + 1, Root),
    Child2 = element(((Index bsr 8) band ?MASK) + 1, Child1),
    Child3 = element(((Index bsr 4) band ?MASK) + 1, Child2),
    element((Index band ?MASK) + 1, Child3);
tree_get({Bits, Root}, Index) ->
    tree_get_node(Root, Bits, Index).

-spec tree_get_node(Node, Bits, Index) -> Entry when
    Node :: root(Item),
    Bits :: non_neg_integer(),
    Index :: index(),
    Entry :: entry(Item),
    Item :: item().
tree_get_node(Leaf, 0, Index) ->
    element((Index band ?MASK) + 1, Leaf);
tree_get_node(Node, Bits, Index) when Bits > 0 ->
    Child = element(((Index bsr Bits) band ?MASK) + 1, Node),
    tree_get_node(Child, Bits - ?SHIFT, Index).

-spec tree_get_leaf(Items, Index) -> Leaf when
    Items :: tree(Item), Index :: index(), Leaf :: leaf(Item), Item :: item().
tree_get_leaf({0, Root}, _Index) ->
    Root;
tree_get_leaf({4, Root}, Index) ->
    element(((Index bsr 4) band ?MASK) + 1, Root);
tree_get_leaf({8, Root}, Index) ->
    Child1 = element(((Index bsr 8) band ?MASK) + 1, Root),
    element(((Index bsr 4) band ?MASK) + 1, Child1);
tree_get_leaf({12, Root}, Index) ->
    Child1 = element(((Index bsr 12) band ?MASK) + 1, Root),
    Child2 = element(((Index bsr 8) band ?MASK) + 1, Child1),
    element(((Index bsr 4) band ?MASK) + 1, Child2);
tree_get_leaf({Bits, Root}, Index) ->
    tree_get_leaf_node(Root, Bits, Index).

-spec tree_get_leaf_node(Node, Bits, Index) -> Leaf when
    Node :: root(Item), Bits :: non_neg_integer(), Index :: index(), Leaf :: leaf(Item), Item :: item().
tree_get_leaf_node(Leaf, 0, _Index) ->
    Leaf;
tree_get_leaf_node(Node, Bits, Index) when Bits > 0 ->
    Child = element(((Index bsr Bits) band ?MASK) + 1, Node),
    tree_get_leaf_node(Child, Bits - ?SHIFT, Index).

-spec tree_set(Items, Index, Entry) -> Items when
    Items :: tree(), Index :: index(), Entry :: entry(Item), Item :: item().
tree_set({0, Root1}, Index, Entry) ->
    Root2 = setelement((Index band ?MASK) + 1, Root1, Entry),
    {0, Root2};
tree_set({4, Root1}, Index, Entry) ->
    ChildIndex1 = (Index bsr 4) band ?MASK,
    Child1 =
        case element(ChildIndex1 + 1, Root1) of
            none -> empty_tree();
            Child1A -> Child1A
        end,
    Child2 = setelement((Index band ?MASK) + 1, Child1, Entry),
    Root2 = setelement(ChildIndex1 + 1, Root1, Child2),
    {4, Root2};
tree_set({8, Root1}, Index, Entry) ->
    ChildIndex1 = (Index bsr 8) band ?MASK,
    Child1 =
        case element(ChildIndex1 + 1, Root1) of
            none -> empty_tree();
            Child1A -> Child1A
        end,
    ChildIndex2 = (Index bsr 4) band ?MASK,
    Child2 =
        case element(ChildIndex2 + 1, Child1) of
            none -> empty_tree();
            Child2A -> Child2A
        end,
    Child3 = setelement((Index band ?MASK) + 1, Child2, Entry),
    Child4 = setelement(ChildIndex2 + 1, Child1, Child3),
    Root2 = setelement(ChildIndex1 + 1, Root1, Child4),
    {8, Root2};
tree_set({12, Root1}, Index, Entry) ->
    ChildIndex1 = (Index bsr 12) band ?MASK,
    Child1 =
        case element(ChildIndex1 + 1, Root1) of
            none -> empty_tree();
            Child1A -> Child1A
        end,
    ChildIndex2 = (Index bsr 8) band ?MASK,
    Child2 =
        case element(ChildIndex2 + 1, Child1) of
            none -> empty_tree();
            Child2A -> Child2A
        end,
    ChildIndex3 = (Index bsr 4) band ?MASK,
    Child3 =
        case element(ChildIndex3 + 1, Child2) of
            none -> empty_tree();
            Child3A -> Child3A
        end,
    Child4 = setelement((Index band ?MASK) + 1, Child3, Entry),
    Child5 = setelement(ChildIndex3 + 1, Child2, Child4),
    Child6 = setelement(ChildIndex2 + 1, Child1, Child5),
    Root2 = setelement(ChildIndex1 + 1, Root1, Child6),
    {12, Root2};
tree_set({Bits, Root1}, Index, Entry) ->
    Root2 = tree_set_node(Root1, Bits, Index, Entry),
    {Bits, Root2}.

-spec tree_set_node(Node, Bits, Index, Entry) -> Node when
    Node :: root(),
    Bits :: non_neg_integer(),
    Index :: index(),
    Entry :: entry(Item),
    Item :: item().
tree_set_node(none, Bits, Index, Entry) ->
    tree_set_node(empty_tree(), Bits, Index, Entry);
tree_set_node(Leaf, 0, Index, Entry) ->
    setelement((Index band ?MASK) + 1, Leaf, Entry);
tree_set_node(Node, Bits, Index, Entry) when Bits > 0 ->
    ChildIndex = (Index bsr Bits) band ?MASK,
    Child1 = element(ChildIndex + 1, Node),
    Child2 = tree_set_node(Child1, Bits - ?SHIFT, Index, Entry),
    setelement(ChildIndex + 1, Node, Child2).

-spec tree_to_list(Root, Bits, Size, AccIn) -> AccOut when
    Root :: root(Item),
    Bits :: non_neg_integer(),
    Size :: non_neg_integer(),
    AccIn :: [Item],
    AccOut :: [Item],
    Item :: item().
tree_to_list(_Root, _Bits, 0, Acc) ->
    Acc;
tree_to_list(Leaf, 0, Size, Acc) ->
    leaf_to_list(Leaf, Size, Acc);
tree_to_list(Node, Bits, Size, Acc) when Bits > 0 ->
    ChildCapacity = 1 bsl Bits,
    LastIndex = Size - 1,
    LastChildIndex = LastIndex bsr Bits,
    LastChildCount = (LastIndex band (ChildCapacity - 1)) + 1,
    tree_to_list_children(Node, Bits, LastChildIndex, LastChildCount, ChildCapacity, Acc).

-spec tree_to_list_children(Node, Bits, ChildIndex, ChildCount, ChildCapacity, AccIn) -> AccOut when
    Node :: root(Item),
    Bits :: pos_integer(),
    ChildIndex :: integer(),
    ChildCount :: pos_integer(),
    ChildCapacity :: pos_integer(),
    AccIn :: [Item],
    AccOut :: [Item],
    Item :: item().
tree_to_list_children(_Node, _Bits, ChildIndex, _ChildCount, _ChildCapacity, Acc) when ChildIndex < 0 ->
    Acc;
tree_to_list_children(Node, Bits, ChildIndex, ChildCount, ChildCapacity, Acc1) ->
    Child = element(ChildIndex + 1, Node),
    Acc2 = tree_to_list(Child, Bits - ?SHIFT, ChildCount, Acc1),
    tree_to_list_children(Node, Bits, ChildIndex - 1, ChildCapacity, ChildCapacity, Acc2).

-spec truncate_drop_one(Items, NewSize) -> Items when
    Items :: tree(Item), NewSize :: pos_integer(), Item :: item().
truncate_drop_one({Bits1, Root1}, NewSize) ->
    Bits2 = root_bits_for_size(NewSize),
    Root2 = tree_set_node(Root1, Bits1, NewSize, none),
    case Bits1 of
        Bits2 ->
            {Bits1, Root2};
        _ ->
            {Bits2, shrink_root(Root2, Bits1, Bits2)}
    end.

-spec truncate_items(Items, OldSize, NewSize) -> Items when
    Items :: tree(Item), OldSize :: pos_integer(), NewSize :: non_neg_integer(), Item :: item().
truncate_items(_Items, _OldSize, 0) ->
    empty_items();
truncate_items(Items, _OldSize, NewSize) when NewSize =< ?LEAFSIZE ->
    {0, build_truncated_leaf(Items, NewSize)};
truncate_items({Bits1, Root1}, OldSize, NewSize) when NewSize > 0 ->
    Bits2 = root_bits_for_size(NewSize),
    OldSize2 = min_int(OldSize, subtree_capacity(Bits2)),
    Root2 = truncate_root(shrink_root(Root1, Bits1, Bits2), Bits2, OldSize2, NewSize),
    {Bits2, Root2}.

-spec truncate_root(Root, Bits, OldSize, NewSize) -> Root when
    Root :: root(Item),
    Bits :: non_neg_integer(),
    OldSize :: pos_integer(),
    NewSize :: pos_integer(),
    Item :: item().
truncate_root(Root, _Bits, OldSize, OldSize) ->
    Root;
truncate_root(Root, 0, OldSize, NewSize) ->
    leaf_clear_from(Root, NewSize + 1, OldSize);
truncate_root(Root, Bits, OldSize, NewSize) when Bits > 0 ->
    ChildCapacity = 1 bsl Bits,
    NewChildIndex = (NewSize - 1) bsr Bits,
    OldChildIndex = (OldSize - 1) bsr Bits,
    NewChildSize = ((NewSize - 1) band (ChildCapacity - 1)) + 1,
    OldChildSize =
        case NewChildIndex of
            OldChildIndex ->
                ((OldSize - 1) band (ChildCapacity - 1)) + 1;
            _ ->
                ChildCapacity
        end,
    Child1 = element(NewChildIndex + 1, Root),
    Child2 = truncate_root(Child1, Bits - ?SHIFT, OldChildSize, NewChildSize),
    clear_children(setelement(NewChildIndex + 1, Root, Child2), NewChildIndex + 1, OldChildIndex).
