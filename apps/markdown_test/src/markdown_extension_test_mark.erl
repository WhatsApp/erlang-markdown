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
-spec can_open(Context) -> boolean() when Context :: markdown_extension_parser:context().
can_open(Context) ->
    case markdown_extension_parser:peek(Context, byte_size(?mark)) of
        {some, Byte} ->
            not is_mark_whitespace(Byte);
        none ->
            false
    end.

%% @private
-spec has_closer(Rest) -> boolean() when Rest :: binary().
has_closer(Rest) ->
    case binary:match(Rest, ?mark) of
        {0, _Length} when byte_size(Rest) > 1 ->
            has_closer(binary:part(Rest, 1, byte_size(Rest) - 1));
        {Pos, _Length} when Pos > 0 ->
            case is_mark_whitespace(binary:at(Rest, Pos - 1)) of
                false ->
                    true;
                true ->
                    Skip = Pos + 1,
                    has_closer(binary:part(Rest, Skip, byte_size(Rest) - Skip))
            end;
        nomatch ->
            false
    end.

%% @private
-spec has_closer_after_open(Context) -> boolean() when
    Context :: markdown_extension_parser:context().
has_closer_after_open(Context) ->
    case markdown_extension_parser:remaining(Context) of
        <<_:2/binary, Rest/bytes>> ->
            has_closer(Rest);
        _ ->
            false
    end.

%% @private
-spec html_enter(Context) -> Result when
    Context :: markdown_extension_html:context(),
    Result :: markdown_extension_html:result().
html_enter(Context) ->
    markdown_extension_html:append_safe_html(Context, <<"<mark>">>).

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
    case markdown_extension_parser:is_open(Context) of
        true ->
            parse_mark_close(Context);
        false ->
            parse_mark_open(Context)
    end.

%% @private
-spec parse_mark_close(Context) -> Result when
    Context :: markdown_extension_parser:context(),
    Result :: markdown_extension_parser:result().
parse_mark_close(Context1) ->
    case can_close(Context1) of
        true ->
            {ok, Context2} = markdown_extension_parser:consume_bytes(Context1, ?mark),
            markdown_extension_parser:exit(Context2);
        false ->
            none
    end.

%% @private
-spec parse_mark_open(Context) -> Result when
    Context :: markdown_extension_parser:context(),
    Result :: markdown_extension_parser:result().
parse_mark_open(Context1) ->
    case can_open(Context1) andalso has_closer_after_open(Context1) of
        true ->
            {ok, Context2} = markdown_extension_parser:enter(Context1),
            markdown_extension_parser:consume_bytes(Context2, ?mark);
        false ->
            none
    end.
