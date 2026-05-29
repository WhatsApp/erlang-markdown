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
-module(markdown_vec_spbt_shim).
-moduledoc """
Stateful property-test adapter for vector implementations.

This module exposes the generated command set used by
`markdown_vec_spbt_statem` through one uniform interface. Each wrapper receives
metadata containing `#{module := Module}` and dispatches to that module, usually
`markdown_vec` for the implementation under test or `markdown_list_vec` for the
reference model.

Calls return `{ok, Value}` when the delegated operation succeeds. Exceptions
from invalid generated commands are normalized to `error`, which lets the
state-machine assertions compare valid results and rejected operations with the
same adapter contract.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

%% New API
-export([
    new/1
]).
%% Instance API
-export([
    append/3,
    contains/3,
    first/2,
    first_option/2,
    flatten/2,
    from/2,
    from_iterator/2,
    from_list/2,
    get/3,
    get_option/3,
    insert/4,
    is_empty/2,
    iterator/2,
    iterator/3,
    last/2,
    last_option/2,
    map/3,
    next/2,
    pop/2,
    pop_option/2,
    push/3,
    reduce/4,
    reduce_right/4,
    reduce_right_while/4,
    reduce_while/4,
    remove/3,
    remove_first/3,
    remove_last/3,
    reverse/2,
    set/4,
    set_last/3,
    size/2,
    sort/2,
    sort_by/3,
    sort_by_key/3,
    split_off/3,
    swap/4,
    swap_remove/3,
    take/3,
    to_list/2,
    truncate/3,
    update/4,
    update_last/3
]).

%% Types
-type index() :: non_neg_integer().
-type item() :: dynamic().
-type iterator() :: dynamic().
-type iterator_order() :: dynamic().
-type metadata() :: #{module := module()}.
-type option(Type) :: markdown_option:t(Type).
-type result(Ok) :: {ok, Ok} | error.
-type system() :: system(item()).
-type system(Item) :: markdown_list_vec:t(Item) | markdown_vec:t(Item).

-export_type([
    index/0,
    iterator/0,
    iterator_order/0,
    item/0,
    metadata/0,
    option/1,
    result/1,
    system/0,
    system/1
]).

%% Macros
-define(result(Expr),
    (try (Expr) of
        Ok -> {ok, Ok}
    catch
        _:_ -> error
    end)
).

%%%=============================================================================
%%% New API
%%%=============================================================================

-spec new(metadata()) -> result(Vec) when Vec :: system().
new(#{module := Module}) ->
    ?result(Module:new()).

%%%=============================================================================
%%% Instance API
%%%=============================================================================

-spec append(metadata(), A, B) -> result(C) when A :: Vec, B :: Vec, C :: Vec, Vec :: system().
append(#{module := Module}, A, B) ->
    ?result(Module:append(A, B)).

-spec contains(metadata(), Vec, Item) -> result(Contains) when Vec :: system(Item), Contains :: boolean().
contains(#{module := Module}, Vec, Item) ->
    ?result(Module:contains(Vec, Item)).

-spec first(metadata(), Vec) -> result(Item) when Vec :: system(Item).
first(#{module := Module}, Vec) ->
    ?result(Module:first(Vec)).

-spec first_option(metadata(), Vec) -> result(OptionItem) when Vec :: system(Item), OptionItem :: option(Item).
first_option(#{module := Module}, Vec) ->
    ?result(Module:first_option(Vec)).

-spec flatten(metadata(), Vec) -> result(FlattenedVec) when Vec :: system(), FlattenedVec :: system().
flatten(#{module := Module}, Vec) ->
    ?result(Module:flatten(Vec)).

-spec from(metadata(), VecOrListOrIterator) -> result(Vec) when VecOrListOrIterator :: dynamic(), Vec :: system().
from(#{module := Module}, VecOrListOrIterator) ->
    ?result(Module:from(VecOrListOrIterator)).

-spec from_iterator(metadata(), Iterator) -> result(Vec) when Iterator :: iterator(), Vec :: system().
from_iterator(#{module := Module}, Iterator) ->
    ?result(Module:from_iterator(Iterator)).

-spec from_list(metadata(), List) -> result(Vec) when List :: [item()], Vec :: system().
from_list(#{module := Module}, List) ->
    ?result(Module:from_list(List)).

-spec get(metadata(), Vec, Index) -> result(Item) when Vec :: system(Item), Index :: index().
get(#{module := Module}, Vec, Index) ->
    ?result(Module:get(Vec, Index)).

-spec get_option(metadata(), Vec, Index) -> result(OptionItem) when
    Vec :: system(Item), Index :: index(), OptionItem :: option(Item).
get_option(#{module := Module}, Vec, Index) ->
    ?result(Module:get_option(Vec, Index)).

-spec insert(metadata(), Vec, Index, Item) -> result(Vec) when Vec :: system(Item), Index :: index().
insert(#{module := Module}, Vec, Index, Item) ->
    ?result(Module:insert(Vec, Index, Item)).

-spec is_empty(metadata(), Vec) -> result(IsEmpty) when Vec :: system(), IsEmpty :: boolean().
is_empty(#{module := Module}, Vec) ->
    ?result(Module:is_empty(Vec)).

-spec iterator(metadata(), Vec) -> result(Iterator) when Vec :: system(), Iterator :: iterator().
iterator(#{module := Module}, Vec) ->
    ?result(Module:iterator(Vec)).

-spec iterator(metadata(), Vec, Order) -> result(Iterator) when
    Vec :: system(), Order :: iterator_order(), Iterator :: iterator().
iterator(#{module := Module}, Vec, Order) ->
    ?result(Module:iterator(Vec, Order)).

-spec last(metadata(), Vec) -> result(Item) when Vec :: system(Item).
last(#{module := Module}, Vec) ->
    ?result(Module:last(Vec)).

-spec last_option(metadata(), Vec) -> result(OptionItem) when Vec :: system(Item), OptionItem :: option(Item).
last_option(#{module := Module}, Vec) ->
    ?result(Module:last_option(Vec)).

-spec map(metadata(), VecIn, MapFun) -> result(VecOut) when
    VecIn :: system(ItemIn), MapFun :: fun((index(), ItemIn) -> ItemOut), VecOut :: system(ItemOut).
map(#{module := Module}, VecIn, MapFun) ->
    ?result(Module:map(VecIn, MapFun)).

-spec next(metadata(), Iterator) -> result(Next) when Iterator :: iterator(), Next :: dynamic().
next(#{module := Module}, Iterator) ->
    ?result(Module:next(Iterator)).

-spec pop(metadata(), Vec) -> result({Vec, Item}) when Vec :: system(Item).
pop(#{module := Module}, Vec) ->
    ?result(Module:pop(Vec)).

-spec pop_option(metadata(), Vec) -> result({Vec, OptionItem}) when
    Vec :: system(Item), OptionItem :: option(Item).
pop_option(#{module := Module}, Vec) ->
    ?result(Module:pop_option(Vec)).

-spec push(metadata(), Vec, Item) -> result(Vec) when Vec :: system(Item).
push(#{module := Module}, Vec, Item) ->
    ?result(Module:push(Vec, Item)).

-spec reduce(metadata(), VecOrIterator, AccIn, Function) -> result(AccOut) when
    VecOrIterator :: system(Item) | iterator(),
    AccIn :: dynamic(),
    Function :: fun((index(), Item, AccIn) -> AccOut),
    AccOut :: dynamic().
reduce(#{module := Module}, VecOrIterator, AccIn, Function) ->
    ?result(Module:reduce(VecOrIterator, AccIn, Function)).

-spec reduce_right(metadata(), VecOrIterator, AccIn, Function) -> result(AccOut) when
    VecOrIterator :: system(Item) | iterator(),
    AccIn :: dynamic(),
    Function :: fun((index(), Item, AccIn) -> AccOut),
    AccOut :: dynamic().
reduce_right(#{module := Module}, VecOrIterator, AccIn, Function) ->
    ?result(Module:reduce_right(VecOrIterator, AccIn, Function)).

-spec reduce_right_while(metadata(), VecOrIterator, AccIn, Function) -> result(AccOut) when
    VecOrIterator :: system(Item) | iterator(),
    AccIn :: dynamic(),
    Function :: fun((index(), Item, AccIn) -> {cont, AccOut} | {halt, AccOut}),
    AccOut :: dynamic().
reduce_right_while(#{module := Module}, VecOrIterator, AccIn, Function) ->
    ?result(Module:reduce_right_while(VecOrIterator, AccIn, Function)).

-spec reduce_while(metadata(), VecOrIterator, AccIn, Function) -> result(AccOut) when
    VecOrIterator :: system(Item) | iterator(),
    AccIn :: dynamic(),
    Function :: fun((index(), Item, AccIn) -> {cont, AccOut} | {halt, AccOut}),
    AccOut :: dynamic().
reduce_while(#{module := Module}, VecOrIterator, AccIn, Function) ->
    ?result(Module:reduce_while(VecOrIterator, AccIn, Function)).

-spec remove(metadata(), Vec, Index) -> result(Vec) when Vec :: system(), Index :: index().
remove(#{module := Module}, Vec, Index) ->
    ?result(Module:remove(Vec, Index)).

-spec remove_first(metadata(), Vec, Item) -> result(Vec) when Vec :: system(Item).
remove_first(#{module := Module}, Vec, Item) ->
    ?result(Module:remove_first(Vec, Item)).

-spec remove_last(metadata(), Vec, Item) -> result(Vec) when Vec :: system(Item).
remove_last(#{module := Module}, Vec, Item) ->
    ?result(Module:remove_last(Vec, Item)).

-spec reverse(metadata(), Vec) -> result(Vec) when Vec :: system().
reverse(#{module := Module}, Vec) ->
    ?result(Module:reverse(Vec)).

-spec set(metadata(), Vec, Index, Item) -> result(Vec) when Vec :: system(Item), Index :: index().
set(#{module := Module}, Vec, Index, Item) ->
    ?result(Module:set(Vec, Index, Item)).

-spec set_last(metadata(), Vec, Item) -> result(Vec) when Vec :: system(Item).
set_last(#{module := Module}, Vec, Item) ->
    ?result(Module:set_last(Vec, Item)).

-spec size(metadata(), Vec) -> result(Size) when Vec :: system(), Size :: non_neg_integer().
size(#{module := Module}, Vec) ->
    ?result(Module:size(Vec)).

-spec sort(metadata(), Vec) -> result(SortedVec) when Vec :: system(), SortedVec :: system().
sort(#{module := Module}, Vec) ->
    ?result(Module:sort(Vec)).

-spec sort_by(metadata(), Vec, OrderFun) -> result(SortedVec) when
    Vec :: system(Item),
    OrderFun :: fun((index(), Item, index(), Item) -> boolean()),
    SortedVec :: system(Item).
sort_by(#{module := Module}, Vec, OrderFun) ->
    ?result(Module:sort_by(Vec, OrderFun)).

-spec sort_by_key(metadata(), Vec, KeyFun) -> result(SortedVec) when
    Vec :: system(Item),
    KeyFun :: fun((index(), Item) -> dynamic()),
    SortedVec :: system(Item).
sort_by_key(#{module := Module}, Vec, KeyFun) ->
    ?result(Module:sort_by_key(Vec, KeyFun)).

-spec split_off(metadata(), Vec, Index) -> result({KeepVec, DropVec}) when
    Vec :: system(Item), KeepVec :: system(Item), DropVec :: system(Item), Index :: index().
split_off(#{module := Module}, Vec, Index) ->
    ?result(Module:split_off(Vec, Index)).

-spec swap(metadata(), Vec, AIndex, BIndex) -> result(Vec) when
    Vec :: system(), AIndex :: index(), BIndex :: index().
swap(#{module := Module}, Vec, AIndex, BIndex) ->
    ?result(Module:swap(Vec, AIndex, BIndex)).

-spec swap_remove(metadata(), Vec, Index) -> result({Vec, Item}) when Vec :: system(Item), Index :: index().
swap_remove(#{module := Module}, Vec, Index) ->
    ?result(Module:swap_remove(Vec, Index)).

-spec take(metadata(), Vec, Index) -> result({Vec, Item}) when Vec :: system(Item), Index :: index().
take(#{module := Module}, Vec, Index) ->
    ?result(Module:take(Vec, Index)).

-spec to_list(metadata(), VecOrIterator) -> result(List) when
    VecOrIterator :: system(Item) | iterator(), List :: [Item].
to_list(#{module := Module}, VecOrIterator) ->
    ?result(Module:to_list(VecOrIterator)).

-spec truncate(metadata(), Vec, Size) -> result(Vec) when Vec :: system(), Size :: non_neg_integer().
truncate(#{module := Module}, Vec, Size) ->
    ?result(Module:truncate(Vec, Size)).

-spec update(metadata(), Vec, Index, UpdateFun) -> result(Vec) when
    Vec :: system(Item), Index :: index(), UpdateFun :: fun((Item) -> Item).
update(#{module := Module}, Vec, Index, UpdateFun) ->
    ?result(Module:update(Vec, Index, UpdateFun)).

-spec update_last(metadata(), Vec, UpdateFun) -> result(Vec) when
    Vec :: system(Item), UpdateFun :: fun((Item) -> Item).
update_last(#{module := Module}, Vec, UpdateFun) ->
    ?result(Module:update_last(Vec, UpdateFun)).
