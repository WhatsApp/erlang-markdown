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
-module(markdown_extension_test_sup).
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
-define(marker, $^).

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
        markdown_extension_html:exit(?MODULE, sup, fun html_sup/1)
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
        markdown_extension_parser:text(?MODULE, sup, <<?marker>>, fun parse_sup/1)
    ].

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec content_valid(Content) -> boolean() when Content :: binary().
content_valid(Content) ->
    not has_unescaped_whitespace(Content, 0).

%% @private
-spec consume_sup(Context, Source) -> Result when
    Context :: markdown_extension_parser:context(),
    Source :: binary(),
    Result :: markdown_extension_parser:result().
consume_sup(Context1, Source) ->
    {ok, Context2} = markdown_extension_parser:enter(Context1),
    case markdown_extension_parser:consume_bytes(Context2, Source) of
        {ok, Context3} ->
            markdown_extension_parser:exit(Context3);
        none ->
            none
    end.

%% @private
-spec find_closing(Bytes) -> OptionOffset when
    Bytes :: binary(),
    OptionOffset :: markdown_types:option(non_neg_integer()).
find_closing(Bytes) ->
    find_closing(Bytes, 0, 0).

%% @private
-spec find_closing(Bytes, Offset, BackslashRun) -> OptionOffset when
    Bytes :: binary(),
    Offset :: non_neg_integer(),
    BackslashRun :: non_neg_integer(),
    OptionOffset :: markdown_types:option(non_neg_integer()).
find_closing(<<?marker, _Rest/bytes>>, Offset, BackslashRun) when BackslashRun rem 2 =:= 0 ->
    {some, Offset};
find_closing(<<$\\, Rest/bytes>>, Offset, BackslashRun) ->
    find_closing(Rest, Offset + 1, BackslashRun + 1);
find_closing(<<_Byte, Rest/bytes>>, Offset, _BackslashRun) ->
    find_closing(Rest, Offset + 1, 0);
find_closing(<<>>, _Offset, _BackslashRun) ->
    none.

%% @private
-spec has_unescaped_whitespace(Bytes, BackslashRun) -> boolean() when
    Bytes :: binary(),
    BackslashRun :: non_neg_integer().
has_unescaped_whitespace(<<Byte, Rest/bytes>>, BackslashRun) when
    Byte =:= $\s; Byte =:= $\t; Byte =:= $\n; Byte =:= $\r
->
    case BackslashRun rem 2 of
        1 ->
            has_unescaped_whitespace(Rest, 0);
        0 ->
            true
    end;
has_unescaped_whitespace(<<$\\, Rest/bytes>>, BackslashRun) ->
    has_unescaped_whitespace(Rest, BackslashRun + 1);
has_unescaped_whitespace(<<_Byte, Rest/bytes>>, _BackslashRun) ->
    has_unescaped_whitespace(Rest, 0);
has_unescaped_whitespace(<<>>, _BackslashRun) ->
    false.

%% @private
-spec html_sup(Context) -> Result when
    Context :: markdown_extension_html:context(),
    Result :: markdown_extension_html:result().
html_sup(Context1) ->
    Source = markdown_extension_html:source(Context1),
    Content = sup_content(Source),
    Attributes = markdown_extension_html:attributes(Context1),
    {ok, Context2} = markdown_extension_html:append_safe_html(Context1, <<"<sup", Attributes/bytes, ">">>),
    {ok, Context3} = markdown_extension_html:append_text(Context2, unescape(Content)),
    markdown_extension_html:append_safe_html(Context3, <<"</sup>">>).

%% @private
-spec is_escapable(Byte) -> boolean() when Byte :: byte().
is_escapable($\s) ->
    true;
is_escapable(Byte) when Byte >= $! andalso Byte =< $/ ->
    true;
is_escapable(Byte) when Byte >= $: andalso Byte =< $@ ->
    true;
is_escapable(Byte) when Byte >= $[ andalso Byte =< $` ->
    true;
is_escapable(Byte) when Byte >= ${ andalso Byte =< $~ ->
    true;
is_escapable(_Byte) ->
    false.

%% @private
-spec parse_sup(Context) -> Result when
    Context :: markdown_extension_parser:context(),
    Result :: markdown_extension_parser:result().
parse_sup(Context) ->
    case sup_source(markdown_extension_parser:remaining(Context)) of
        {some, Source} ->
            consume_sup(Context, Source);
        none ->
            none
    end.

%% @private
-spec sup_content(Source) -> Content when Source :: binary(), Content :: binary().
sup_content(<<?marker, Rest/bytes>>) when byte_size(Rest) > 0 ->
    ContentSize = byte_size(Rest) - 1,
    binary:part(Rest, 0, ContentSize).

%% @private
-spec sup_source(Remaining) -> OptionSource when
    Remaining :: binary(),
    OptionSource :: markdown_types:option(binary()).
sup_source(<<?marker, ContentAndRest/bytes>>) ->
    case find_closing(ContentAndRest) of
        {some, 0} ->
            none;
        {some, ContentSize} ->
            Content = binary:part(ContentAndRest, 0, ContentSize),
            case content_valid(Content) of
                true ->
                    SourceSize = ContentSize + 2,
                    {some, binary:part(<<?marker, ContentAndRest/bytes>>, 0, SourceSize)};
                false ->
                    none
            end;
        none ->
            none
    end;
sup_source(_Remaining) ->
    none.

%% @private
-spec unescape(Bytes) -> Unescaped when Bytes :: binary(), Unescaped :: binary().
unescape(Bytes) ->
    list_to_binary(lists:reverse(unescape(Bytes, []))).

%% @private
-spec unescape(Bytes, Acc) -> Unescaped when
    Bytes :: binary(),
    Acc :: [byte()],
    Unescaped :: [byte()].
unescape(<<$\\, Byte, Rest/bytes>>, Acc) ->
    case is_escapable(Byte) of
        true ->
            unescape(Rest, [Byte | Acc]);
        false ->
            unescape(<<Byte, Rest/bytes>>, [$\\ | Acc])
    end;
unescape(<<Byte, Rest/bytes>>, Acc) ->
    unescape(Rest, [Byte | Acc]);
unescape(<<>>, Acc) ->
    Acc.
