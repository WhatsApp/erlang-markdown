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
-module(markdown_extension_parser).
-moduledoc """
Parser hook helpers for markdown extensions.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-compile({no_auto_import, [exit/1]}).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_parser.hrl").

%% API
-export([
    consume_bytes/2,
    consume_line/1,
    consume_marker/1,
    enter/1,
    exit/1,
    flow/4,
    is_open/1,
    markers/3,
    peek/2,
    previous/1,
    remaining/1,
    start/2,
    starts_with/2,
    text/4
]).

%% Types
-record(markdown_extension_parser_hook, {
    content :: content(),
    module :: module(),
    name :: atom(),
    markers :: binary(),
    start :: start()
}).

-record(markdown_extension_parser_context, {
    tokenizer :: markdown_tokenizer:t(),
    name :: markdown_event:name()
}).

-type content() :: flow | text.
-opaque context() :: #markdown_extension_parser_context{}.
-type hook() :: #markdown_extension_parser_hook{}.
-type result() :: none | {ok, context()}.
-type start_result() :: none | {ok, markdown_tokenizer:t()}.
-type start() :: fun((context()) -> result()).

-export_type([
    content/0,
    context/0,
    hook/0,
    result/0,
    start/0
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-spec consume_bytes(Context, Bytes) -> Result when
    Context :: context(), Bytes :: binary(), Result :: result().
consume_bytes(Context1 = #markdown_extension_parser_context{tokenizer = Tokenizer1}, Bytes) when
    is_binary(Bytes) andalso byte_size(Bytes) > 0
->
    case starts_with(Context1, Bytes) of
        true ->
            Tokenizer2 = consume_bytes_tokenizer(Tokenizer1, Bytes),
            {ok, Context1#markdown_extension_parser_context{tokenizer = Tokenizer2}};
        false ->
            none
    end;
consume_bytes(_Context, _Bytes) ->
    none.

-spec consume_line(Context) -> Result when
    Context :: context(),
    Result :: result().
consume_line(
    Context1 = #markdown_extension_parser_context{
        tokenizer = Tokenizer1 = #markdown_tokenizer{current = {some, _Current}},
        name = Name
    }
) ->
    Tokenizer2 = markdown_tokenizer:enter(Tokenizer1, Name),
    consume_line_inside(Context1#markdown_extension_parser_context{tokenizer = Tokenizer2});
consume_line(_Context) ->
    none.

-spec consume_marker(Context) -> Result when
    Context :: context(),
    Result :: result().
consume_marker(
    Context = #markdown_extension_parser_context{
        tokenizer = Tokenizer1 = #markdown_tokenizer{current = {some, _Current}},
        name = Name
    }
) ->
    Tokenizer2 = markdown_tokenizer:enter(Tokenizer1, Name),
    Tokenizer3 = markdown_tokenizer:consume(Tokenizer2),
    Tokenizer4 = markdown_tokenizer:exit(Tokenizer3, Name),
    {ok, Context#markdown_extension_parser_context{tokenizer = Tokenizer4}};
consume_marker(_Context) ->
    none.

-spec enter(Context) -> Result when Context :: context(), Result :: result().
enter(
    Context1 = #markdown_extension_parser_context{
        tokenizer = Tokenizer1,
        name = Name
    }
) ->
    Tokenizer2 = markdown_tokenizer:enter(Tokenizer1, Name),
    {ok, Context1#markdown_extension_parser_context{tokenizer = Tokenizer2}}.

-spec exit(Context) -> Result when Context :: context(), Result :: result().
exit(
    Context1 = #markdown_extension_parser_context{
        tokenizer = Tokenizer1,
        name = Name
    }
) ->
    Tokenizer2 = markdown_tokenizer:exit(Tokenizer1, Name),
    {ok, Context1#markdown_extension_parser_context{tokenizer = Tokenizer2}}.

-spec flow(Module, Name, Markers, Start) -> Hook when
    Module :: module(),
    Name :: atom(),
    Markers :: binary(),
    Start :: start(),
    Hook :: hook().
flow(Module, Name, Markers, Start) ->
    new(flow, Module, Name, Markers, Start).

-spec is_open(Context) -> boolean() when Context :: context().
is_open(#markdown_extension_parser_context{
    tokenizer = #markdown_tokenizer{stack = Stack},
    name = Name
}) ->
    markdown_vec:last_option(Stack) =:= {some, Name}.

-spec markers(BaseMarkers, Content, Registry) -> Markers when
    BaseMarkers :: binary(),
    Content :: content(),
    Registry :: markdown_extension_registry:t(),
    Markers :: binary().
markers(BaseMarkers, Content, Registry) ->
    Hooks = markdown_extension_registry:parser_hooks(Registry),
    ExtensionMarkers = collect_markers(Content, Hooks),
    merge_markers(BaseMarkers, ExtensionMarkers).

-spec peek(Context, Offset) -> OptionByte when
    Context :: context(), Offset :: non_neg_integer(), OptionByte :: markdown_types:option(byte()).
peek(Context, Offset) when is_integer(Offset) andalso Offset >= 0 ->
    Remaining = remaining(Context),
    case Offset < byte_size(Remaining) of
        true ->
            {some, binary:at(Remaining, Offset)};
        false ->
            none
    end.

-spec previous(Context) -> OptionByte when
    Context :: context(), OptionByte :: markdown_types:option(byte()).
previous(#markdown_extension_parser_context{tokenizer = #markdown_tokenizer{previous = OptionPrevious}}) ->
    OptionPrevious.

-spec remaining(Context) -> Remaining when Context :: context(), Remaining :: binary().
remaining(#markdown_extension_parser_context{
    tokenizer = #markdown_tokenizer{
        parse_state = #markdown_parse_state{bytes = Bytes},
        point = #markdown_point{offset = Offset}
    }
}) when Offset =< byte_size(Bytes) ->
    binary:part(Bytes, Offset, byte_size(Bytes) - Offset);
remaining(#markdown_extension_parser_context{}) ->
    <<>>.

-spec start(Content, Tokenizer) -> Result when
    Content :: content(),
    Tokenizer :: markdown_tokenizer:t(),
    Result :: start_result().
start(
    Content,
    Tokenizer = #markdown_tokenizer{
        current = {some, Current},
        parse_state = #markdown_parse_state{options = #markdown_parse_options{extensions = Registry}}
    }
) ->
    Hooks = markdown_extension_registry:parser_hooks(Registry),
    start_hook(Content, Current, Hooks, Tokenizer);
start(_Content, _Tokenizer) ->
    none.

-spec starts_with(Context, Prefix) -> boolean() when Context :: context(), Prefix :: binary().
starts_with(Context, Prefix) when is_binary(Prefix) ->
    Remaining = remaining(Context),
    PrefixSize = byte_size(Prefix),
    PrefixSize =< byte_size(Remaining) andalso binary:part(Remaining, 0, PrefixSize) =:= Prefix.

-spec text(Module, Name, Markers, Start) -> Hook when
    Module :: module(),
    Name :: atom(),
    Markers :: binary(),
    Start :: start(),
    Hook :: hook().
text(Module, Name, Markers, Start) ->
    new(text, Module, Name, Markers, Start).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec collect_markers(Content, Hooks) -> Markers when
    Content :: content(), Hooks :: [hook()], Markers :: binary().
collect_markers(Content, Hooks) ->
    lists:foldl(
        fun
            (#markdown_extension_parser_hook{content = HookContent, markers = Markers}, Acc) when
                HookContent =:= Content
            ->
                merge_markers(Acc, Markers);
            (#markdown_extension_parser_hook{}, Acc) ->
                Acc
        end,
        <<>>,
        Hooks
    ).

%% @private
-spec consume_bytes_tokenizer(Tokenizer, Bytes) -> Tokenizer when
    Tokenizer :: markdown_tokenizer:t(), Bytes :: binary().
consume_bytes_tokenizer(Tokenizer, <<>>) ->
    Tokenizer#markdown_tokenizer{consumed = true, current = none};
consume_bytes_tokenizer(Tokenizer1, <<Byte:8, Rest/bytes>>) ->
    Tokenizer2 = markdown_tokenizer:consume(Tokenizer1#markdown_tokenizer{
        consumed = false,
        current = {some, Byte}
    }),
    consume_bytes_tokenizer(Tokenizer2, Rest).

%% @private
-spec consume_line_inside(Context) -> Result when
    Context :: context(),
    Result :: result().
consume_line_inside(
    Context = #markdown_extension_parser_context{
        tokenizer = Tokenizer1 = #markdown_tokenizer{current = {some, $\n}},
        name = Name
    }
) ->
    Tokenizer2 = markdown_tokenizer:exit(Tokenizer1, Name),
    {ok, Context#markdown_extension_parser_context{tokenizer = Tokenizer2}};
consume_line_inside(
    Context = #markdown_extension_parser_context{
        tokenizer = Tokenizer1 = #markdown_tokenizer{current = {some, _Current}}
    }
) ->
    Tokenizer2 = markdown_tokenizer:consume(Tokenizer1),
    consume_line_inside(Context#markdown_extension_parser_context{tokenizer = Tokenizer2});
consume_line_inside(
    Context = #markdown_extension_parser_context{
        tokenizer = Tokenizer1 = #markdown_tokenizer{current = none},
        name = Name
    }
) ->
    Tokenizer2 = markdown_tokenizer:exit(Tokenizer1, Name),
    {ok, Context#markdown_extension_parser_context{tokenizer = Tokenizer2}}.

%% @private
-spec marker_matches(Markers, Current) -> boolean() when Markers :: binary(), Current :: byte().
marker_matches(Markers, Current) ->
    binary:match(Markers, <<Current:8>>) =/= nomatch.

%% @private
-spec merge_markers(BaseMarkers, ExtensionMarkers) -> Markers when
    BaseMarkers :: binary(), ExtensionMarkers :: binary(), Markers :: binary().
merge_markers(BaseMarkers, ExtensionMarkers) ->
    merge_marker_list(binary_to_list(ExtensionMarkers), BaseMarkers).

%% @private
-spec merge_marker_list(MarkerList, Acc) -> Markers when MarkerList :: [byte()], Acc :: binary(), Markers :: binary().
merge_marker_list([], Acc) ->
    Acc;
merge_marker_list([Marker | Rest], Acc) ->
    case marker_matches(Acc, Marker) of
        true ->
            merge_marker_list(Rest, Acc);
        false ->
            merge_marker_list(Rest, <<Acc/binary, Marker:8>>)
    end.

%% @private
-spec new(Content, Module, Name, Markers, Start) -> Hook when
    Content :: content(),
    Module :: module(),
    Name :: atom(),
    Markers :: binary(),
    Start :: start(),
    Hook :: hook().
new(Content, Module, Name, Markers, Start) when
    is_atom(Module) andalso is_atom(Name) andalso is_binary(Markers) andalso byte_size(Markers) > 0 andalso
        is_function(Start, 1)
->
    #markdown_extension_parser_hook{
        content = Content,
        module = Module,
        name = Name,
        markers = Markers,
        start = Start
    }.

%% @private
-spec start_hook(Content, Current, Hooks, Tokenizer) -> Result when
    Content :: content(),
    Current :: byte(),
    Hooks :: [hook()],
    Tokenizer :: markdown_tokenizer:t(),
    Result :: start_result().
start_hook(_Content, _Current, [], _Tokenizer) ->
    none;
start_hook(
    Content,
    Current,
    [
        #markdown_extension_parser_hook{
            content = Content,
            module = Module,
            name = Name,
            markers = Markers,
            start = Start
        }
        | Rest
    ],
    Tokenizer
) ->
    case marker_matches(Markers, Current) of
        true ->
            Context = #markdown_extension_parser_context{
                tokenizer = Tokenizer,
                name = {extension, Module, Name}
            },
            case Start(Context) of
                {ok, #markdown_extension_parser_context{tokenizer = Tokenizer2}} ->
                    {ok, Tokenizer2};
                none ->
                    start_hook(Content, Current, Rest, Tokenizer)
            end;
        false ->
            start_hook(Content, Current, Rest, Tokenizer)
    end;
start_hook(Content, Current, [_Hook | Rest], Tokenizer) ->
    start_hook(Content, Current, Rest, Tokenizer).
