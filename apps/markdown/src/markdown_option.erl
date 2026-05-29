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
-module(markdown_option).
-moduledoc """
Helpers for optional values.

The local option representation is `none | {some, Value}`. `none` represents
the absence of a value, while `{some, Value}` carries a present value. This is
the concrete term shape behind `markdown_option:t/1` and the shared
`markdown_types:option/1` alias used by parser records and API specs.

Use `none/0`, `some/1`, and `map/2` when constructing or transforming option
terms. Most other option idioms are written directly with Erlang pattern
matching, for example by matching `none` and `{some, Value}` in a `case` or
function clause. Guard-friendly checks live in `markdown_util.hrl` as
`?is_option_none`, `?is_option_some`, and typed variants such as
`?is_option_binary`; the module does not duplicate those macros as functions.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2025-03-04", modified => "2025-03-04"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

%% New API
-export([
    none/0,
    some/1
]).
%% Instance API
-export([
    map/2
]).

%% Types
-doc "Function used by `map/2` to transform the value in a present option.".
-type map_func() :: map_func(value(), value()).
-type map_func(ValueIn, ValueOut) ::
    fun((ValueIn) -> ValueOut).
-doc "Optional value represented as `none` or `{some, Value}`.".
-type t() :: t(value()).
-type t(Value) :: none | {some, Value}.
-doc "Any value that may be carried by an option.".
-type value() :: dynamic().

-export_type([
    map_func/0,
    map_func/2,
    t/0,
    t/1,
    value/0
]).

%%%=============================================================================
%%% New API functions
%%%=============================================================================

-doc "Return the empty optional value.".
-spec none() -> Option when Option :: t().
none() -> none.

-doc "Wrap `Value` in a present optional value.".
-spec some(Value) -> Option when Option :: t(Value), Value :: value().
some(Value) ->
    {some, Value}.

%%%=============================================================================
%%% Instance API functions
%%%=============================================================================

-doc """
Transform a present optional value.

Returns `none` unchanged. For `{some, ValueIn}`, calls `MapFun` with `ValueIn`
and returns `{some, ValueOut}`.
""".
-spec map(OptionIn, MapFun) -> OptionOut when
    OptionIn :: t(ValueIn),
    ValueIn :: value(),
    MapFun :: map_func(ValueIn, ValueOut),
    ValueOut :: value(),
    OptionOut :: t(ValueOut).
map(none, MapFun) when is_function(MapFun, 1) ->
    none;
map({some, ValueIn}, MapFun) when is_function(MapFun, 1) ->
    ValueOut = MapFun(ValueIn),
    {some, ValueOut}.
