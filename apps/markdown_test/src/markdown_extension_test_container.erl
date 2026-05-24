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
-module(markdown_extension_test_container).
-moduledoc false.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").
-behaviour(markdown_extension).

%% API
-export([
    constructs/1,
    html_hooks/1,
    id/0,
    init/1,
    parser_hooks/1
]).

%% Macros
-define(container_name, <<"name">>).
-define(marker_byte, $:).
-define(min_marker_size, 3).

-spec constructs(State) -> Constructs when
    State :: markdown_extension:state(),
    Constructs :: markdown_extension:constructs().
constructs(_State) ->
    #{}.

-spec html_hooks(State) -> Hooks when
    State :: markdown_extension:state(),
    Hooks :: markdown_extension:html_hooks().
html_hooks(_State) ->
    [
        markdown_extension_html:enter(?MODULE, container, fun html_enter/1),
        markdown_extension_html:exit(?MODULE, container, fun html_exit/1)
    ].

-spec id() -> Id when Id :: module().
id() ->
    ?MODULE.

-spec init(Options) -> Result when Options :: map(), Result :: markdown_extension:init_result().
init(Options) ->
    {ok, Options}.

-spec parser_hooks(State) -> Hooks when
    State :: markdown_extension:state(),
    Hooks :: markdown_extension:parser_hooks().
parser_hooks(_State) ->
    [
        markdown_extension_parser:flow(?MODULE, container, <<?marker_byte>>, fun parse_container/1)
    ].

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec close_container(Context) -> Result when
    Context :: markdown_extension_parser:context(),
    Result :: markdown_extension_parser:result().
close_container(Context1) ->
    case closing_source(markdown_extension_parser:remaining(Context1)) of
        {some, Source} ->
            case markdown_extension_parser:consume_bytes(Context1, Source) of
                {ok, Context2} ->
                    markdown_extension_parser:exit(Context2);
                none ->
                    none
            end;
        none ->
            none
    end.

%% @private
-spec closing_line(Line) -> boolean() when Line :: binary().
closing_line(Line) ->
    RunLength = marker_run_length(Line),
    RunLength >= ?min_marker_size andalso only_space_or_tab(binary_part(Line, RunLength, byte_size(Line) - RunLength)).

%% @private
-spec closing_offset(Source, Offset) -> OptionOffset when
    Source :: binary(),
    Offset :: non_neg_integer(),
    OptionOffset :: markdown_types:option(non_neg_integer()).
closing_offset(Source, Offset) when Offset < byte_size(Source) ->
    {LineEnd, NextOffset} = line_bounds(Source, Offset),
    Line = binary:part(Source, Offset, LineEnd - Offset),
    case closing_line(Line) of
        true ->
            {some, Offset};
        false ->
            closing_offset(Source, NextOffset)
    end;
closing_offset(_Source, _Offset) ->
    none.

%% @private
-spec closing_source(Remaining) -> OptionSource when
    Remaining :: binary(),
    OptionSource :: markdown_types:option(binary()).
closing_source(Remaining) ->
    {LineEnd, _NextOffset} = line_bounds(Remaining, 0),
    Line = binary:part(Remaining, 0, LineEnd),
    case closing_line(Line) of
        true ->
            {some, binary:part(Remaining, 0, LineEnd)};
        false ->
            none
    end.

%% @private
-spec html_enter(Context) -> Result when
    Context :: markdown_extension_html:context(),
    Result :: markdown_extension_html:result().
html_enter(Context) ->
    markdown_extension_html:append_safe_html(Context, <<"<div class=\"name\">">>).

%% @private
-spec html_exit(Context) -> Result when
    Context :: markdown_extension_html:context(),
    Result :: markdown_extension_html:result().
html_exit(Context) ->
    markdown_extension_html:append_safe_html(Context, <<"</div>">>).

%% @private
-spec line_bounds(Source, Offset) -> Bounds when
    Source :: binary(),
    Offset :: non_neg_integer(),
    Bounds :: {LineEnd :: non_neg_integer(), NextOffset :: non_neg_integer()}.
line_bounds(Source, Offset) when Offset < byte_size(Source) ->
    Scope = {Offset, byte_size(Source) - Offset},
    case binary:match(Source, <<"\n">>, [{scope, Scope}]) of
        {LineFeed, 1} ->
            LineEnd =
                case LineFeed > Offset andalso binary:at(Source, LineFeed - 1) =:= $\r of
                    true ->
                        LineFeed - 1;
                    false ->
                        LineFeed
                end,
            {LineEnd, LineFeed + 1};
        nomatch ->
            {byte_size(Source), byte_size(Source)}
    end;
line_bounds(Source, _Offset) ->
    Size = byte_size(Source),
    {Size, Size}.

%% @private
-spec marker_run_length(Line) -> RunLength when Line :: binary(), RunLength :: non_neg_integer().
marker_run_length(Line) ->
    marker_run_length(Line, 0).

%% @private
-spec marker_run_length(Line, Count) -> RunLength when
    Line :: binary(),
    Count :: non_neg_integer(),
    RunLength :: non_neg_integer().
marker_run_length(<<?marker_byte, Rest/bytes>>, Count) ->
    marker_run_length(Rest, Count + 1);
marker_run_length(_Line, Count) ->
    Count.

%% @private
-spec only_space_or_tab(Bytes) -> boolean() when Bytes :: binary().
only_space_or_tab(<<$\s, Rest/bytes>>) ->
    only_space_or_tab(Rest);
only_space_or_tab(<<$\t, Rest/bytes>>) ->
    only_space_or_tab(Rest);
only_space_or_tab(<<>>) ->
    true;
only_space_or_tab(_Bytes) ->
    false.

%% @private
-spec opening(Source) -> Result when
    Source :: binary(),
    Result :: none | {ok, ContentStart :: non_neg_integer()}.
opening(Source) ->
    {LineEnd, ContentStart} = line_bounds(Source, 0),
    Line = binary:part(Source, 0, LineEnd),
    case opening_marker_size(Line) of
        {some, _MarkerSize} ->
            {ok, ContentStart};
        none ->
            none
    end.

%% @private
-spec opening_marker_size(Line) -> OptionMarkerSize when
    Line :: binary(),
    OptionMarkerSize :: markdown_types:option(pos_integer()).
opening_marker_size(Line) ->
    MarkerSize = marker_run_length(Line),
    Tail = binary:part(Line, MarkerSize, byte_size(Line) - MarkerSize),
    case MarkerSize >= ?min_marker_size andalso valid_opening_tail(trim_start(Tail)) of
        true ->
            {some, MarkerSize};
        false ->
            none
    end.

%% @private
-spec parse_container(Context) -> Result when
    Context :: markdown_extension_parser:context(),
    Result :: markdown_extension_parser:result().
parse_container(Context) ->
    case markdown_extension_parser:is_open(Context) of
        true ->
            close_container(Context);
        false ->
            open_container(Context)
    end.

%% @private
-spec trim_start(Bytes) -> Trimmed when Bytes :: binary(), Trimmed :: binary().
trim_start(<<$\s, Rest/bytes>>) ->
    trim_start(Rest);
trim_start(<<$\t, Rest/bytes>>) ->
    trim_start(Rest);
trim_start(Bytes) ->
    Bytes.

%% @private
-spec open_container(Context) -> Result when
    Context :: markdown_extension_parser:context(),
    Result :: markdown_extension_parser:result().
open_container(Context1) ->
    Remaining = markdown_extension_parser:remaining(Context1),
    case opening_source(Remaining) of
        {some, Source} ->
            {ok, Context2} = markdown_extension_parser:enter(Context1),
            markdown_extension_parser:consume_bytes(Context2, Source);
        none ->
            none
    end.

%% @private
-spec opening_source(Remaining) -> OptionSource when
    Remaining :: binary(),
    OptionSource :: markdown_types:option(binary()).
opening_source(Remaining) ->
    case opening(Remaining) of
        {ok, ContentStart} ->
            case closing_offset(Remaining, ContentStart) of
                {some, _CloseStart} ->
                    {LineEnd, _NextOffset} = line_bounds(Remaining, 0),
                    {some, binary:part(Remaining, 0, LineEnd)};
                none ->
                    none
            end;
        none ->
            none
    end.

%% @private
-spec valid_opening_tail(Tail) -> boolean() when Tail :: binary().
valid_opening_tail(Tail) when byte_size(Tail) >= byte_size(?container_name) ->
    NameSize = byte_size(?container_name),
    case binary:part(Tail, 0, NameSize) of
        ?container_name ->
            Rest = binary:part(Tail, NameSize, byte_size(Tail) - NameSize),
            Rest =:= <<>> orelse is_space_or_tab(binary:at(Rest, 0));
        _Other ->
            false
    end;
valid_opening_tail(_Tail) ->
    false.

%% @private
-spec is_space_or_tab(Byte) -> boolean() when Byte :: byte().
is_space_or_tab($\s) ->
    true;
is_space_or_tab($\t) ->
    true;
is_space_or_tab(_Byte) ->
    false.
