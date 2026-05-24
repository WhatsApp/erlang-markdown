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
-module(markdown_extension_test_mark).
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
-define(mark, <<"==">>).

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
        markdown_extension_html:enter(?MODULE, mark, fun html_enter/1),
        markdown_extension_html:exit(?MODULE, mark, fun html_exit/1)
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
        markdown_extension_parser:text(?MODULE, mark, <<"=">>, fun parse_mark/1)
    ].

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec can_close(Context) -> boolean() when Context :: markdown_extension_parser:context().
can_close(Context) ->
    case markdown_extension_parser:previous(Context) of
        {some, Byte} ->
            not is_mark_whitespace(Byte);
        none ->
            false
    end.

%% @private
-spec can_open(Context, RunLength) -> boolean() when
    Context :: markdown_extension_parser:context(),
    RunLength :: pos_integer().
can_open(Context, RunLength) ->
    case markdown_extension_parser:peek(Context, RunLength) of
        {some, Byte} ->
            not is_mark_whitespace(Byte);
        none ->
            false
    end.

%% @private
-spec consume_mark_closes(Context, PairCount) -> Result when
    Context :: markdown_extension_parser:context(),
    PairCount :: non_neg_integer(),
    Result :: markdown_extension_parser:result().
consume_mark_closes(Context, 0) ->
    {ok, Context};
consume_mark_closes(Context1, PairCount) ->
    case markdown_extension_parser:is_open(Context1) of
        true ->
            case markdown_extension_parser:consume_bytes(Context1, ?mark) of
                {ok, Context2} ->
                    {ok, Context3} = markdown_extension_parser:exit(Context2),
                    consume_mark_closes(Context3, PairCount - 1);
                none ->
                    none
            end;
        false ->
            {ok, Context1}
    end.

%% @private
-spec consume_mark_opens(Context, PairCount) -> Result when
    Context :: markdown_extension_parser:context(),
    PairCount :: non_neg_integer(),
    Result :: markdown_extension_parser:result().
consume_mark_opens(Context, 0) ->
    {ok, Context};
consume_mark_opens(Context1, PairCount) ->
    {ok, Context2} = markdown_extension_parser:enter(Context1),
    case markdown_extension_parser:consume_bytes(Context2, ?mark) of
        {ok, Context3} ->
            consume_mark_opens(Context3, PairCount - 1);
        none ->
            none
    end.

%% @private
-spec has_closer(Rest) -> boolean() when Rest :: binary().
has_closer(Rest) ->
    case binary:match(Rest, ?mark) of
        {0, _Length} when byte_size(Rest) > 1 ->
            has_closer(binary:part(Rest, 1, byte_size(Rest) - 1));
        {Pos, _Length} when Pos > 0 ->
            Before = binary:part(Rest, 0, Pos),
            case has_mark_boundary(Before) of
                true ->
                    false;
                false ->
                    has_closer_at(Rest, Pos)
            end;
        nomatch ->
            false
    end.

%% @private
-spec has_mark_boundary(Bytes) -> boolean() when Bytes :: binary().
has_mark_boundary(Bytes) ->
    has_mark_line_ending(Bytes) orelse
        binary:match(Bytes, <<"`">>) =/= nomatch orelse
        binary:match(Bytes, <<"[">>) =/= nomatch orelse
        binary:match(Bytes, <<"]">>) =/= nomatch orelse
        mark_ends_with(Bytes, <<"**">>).

%% @private
-spec mark_ends_with(Bytes, Suffix) -> boolean() when
    Bytes :: binary(),
    Suffix :: binary().
mark_ends_with(Bytes, Suffix) when byte_size(Bytes) >= byte_size(Suffix) ->
    Size = byte_size(Suffix),
    binary:part(Bytes, byte_size(Bytes) - Size, Size) =:= Suffix;
mark_ends_with(_Bytes, _Suffix) ->
    false.

%% @private
-spec has_closer_at(Rest, Pos) -> boolean() when
    Rest :: binary(),
    Pos :: pos_integer().
has_closer_at(Rest, Pos) ->
    case is_mark_whitespace(binary:at(Rest, Pos - 1)) of
        false ->
            true;
        true ->
            Skip = Pos + 1,
            has_closer(binary:part(Rest, Skip, byte_size(Rest) - Skip))
    end.

%% @private
-spec has_mark_line_ending(Bytes) -> boolean() when Bytes :: binary().
has_mark_line_ending(<<$\n, _Rest/bytes>>) ->
    true;
has_mark_line_ending(<<$\r, _Rest/bytes>>) ->
    true;
has_mark_line_ending(<<_Byte, Rest/bytes>>) ->
    has_mark_line_ending(Rest);
has_mark_line_ending(<<>>) ->
    false.

%% @private
-spec has_closer_after_open(Context, RunLength) -> boolean() when
    Context :: markdown_extension_parser:context(),
    RunLength :: pos_integer().
has_closer_after_open(Context, RunLength) ->
    case markdown_extension_parser:remaining(Context) of
        <<_:RunLength/binary, Rest/bytes>> ->
            has_closer(Rest);
        _ ->
            false
    end.

%% @private
-spec html_enter(Context) -> Result when
    Context :: markdown_extension_html:context(),
    Result :: markdown_extension_html:result().
html_enter(Context) ->
    Attributes = markdown_extension_html:attributes(Context),
    markdown_extension_html:append_safe_html(Context, <<"<mark", Attributes/bytes, ">">>).

%% @private
-spec html_exit(Context) -> Result when
    Context :: markdown_extension_html:context(),
    Result :: markdown_extension_html:result().
html_exit(Context) ->
    markdown_extension_html:append_safe_html(Context, <<"</mark>">>).

%% @private
-spec is_mark_whitespace(Byte) -> boolean() when Byte :: byte().
is_mark_whitespace($\s) ->
    true;
is_mark_whitespace($\t) ->
    true;
is_mark_whitespace($\n) ->
    true;
is_mark_whitespace($\r) ->
    true;
is_mark_whitespace(_Byte) ->
    false.

%% @private
-spec mark_run_length(Context) -> RunLength when
    Context :: markdown_extension_parser:context(),
    RunLength :: non_neg_integer().
mark_run_length(Context) ->
    mark_run_length(markdown_extension_parser:remaining(Context), 0).

%% @private
-spec mark_run_length(Remaining, Count) -> RunLength when
    Remaining :: binary(),
    Count :: non_neg_integer(),
    RunLength :: non_neg_integer().
mark_run_length(<<$=, Rest/bytes>>, Count) ->
    mark_run_length(Rest, Count + 1);
mark_run_length(_Remaining, Count) ->
    Count.

%% @private
-spec parse_mark(Context) -> Result when
    Context :: markdown_extension_parser:context(),
    Result :: markdown_extension_parser:result().
parse_mark(Context) ->
    case markdown_extension_parser:starts_with(Context, ?mark) of
        true ->
            parse_mark_sequence(Context);
        false ->
            none
    end.

%% @private
-spec parse_mark_sequence(Context) -> Result when
    Context :: markdown_extension_parser:context(),
    Result :: markdown_extension_parser:result().
parse_mark_sequence(Context) ->
    RunLength = mark_run_length(Context),
    PairCount = RunLength div byte_size(?mark),
    case PairCount of
        0 ->
            none;
        _ ->
            parse_mark_run(Context, RunLength, PairCount)
    end.

%% @private
-spec parse_mark_run(Context, RunLength, PairCount) -> Result when
    Context :: markdown_extension_parser:context(),
    RunLength :: pos_integer(),
    PairCount :: pos_integer(),
    Result :: markdown_extension_parser:result().
parse_mark_run(Context, RunLength, PairCount) ->
    CanClose = markdown_extension_parser:is_open(Context) andalso can_close(Context),
    CanOpen = can_open(Context, RunLength) andalso has_closer_after_open(Context, RunLength),
    case {CanClose, CanOpen, RunLength rem byte_size(?mark)} of
        {true, _CanOpen, _Remainder} ->
            consume_mark_closes(Context, PairCount);
        {false, true, 0} ->
            consume_mark_opens(Context, PairCount);
        {false, true, _Remainder} ->
            none;
        {false, false, _Remainder} ->
            none
    end.
