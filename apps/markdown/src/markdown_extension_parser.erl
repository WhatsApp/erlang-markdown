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

This module is the Erlang extension-author API for adding tokenizer starts at
runtime. Extension modules return `flow/4` and `text/4` hooks from their
`markdown_extension:parser_hooks/1` callback. Each hook declares the bytes that
can start it and a callback of type `start/0`.

A parser callback receives an opaque `context/0` containing the current
tokenizer and the extension event name. It returns `{ok, Context}` after it has
accepted input, or `none` to let the dispatcher try the next registered hook.
Helpers in this module consume bytes and open or close the extension event while
preserving the tokenizer state carried by the context.

Extension events are named `{extension, Module, Name}`, where `Module` and
`Name` are the values passed to `flow/4` or `text/4`.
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

-doc "Parser content stream that a hook can extend.".
-type content() :: flow | text.

-doc """
Opaque parser callback context.

Pass the returned context from one helper to the next. Do not inspect or retain
it outside a single parser callback invocation.
""".
-opaque context() :: #markdown_extension_parser_context{}.

-doc "Registered parser hook record built with `flow/4` or `text/4`.".
-type hook() :: #markdown_extension_parser_hook{}.

-doc """
Parser callback result.

Return `{ok, Context}` when the hook accepts and updates the tokenizer. Return
`none` when the current input does not belong to the hook.
""".
-type result() :: none | {ok, context()}.
-type start_result() :: none | {ok, markdown_tokenizer:t()}.

-doc "Parser start callback run by `start/2` for a matching marker byte.".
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

-doc """
Consume `Bytes` from the current input.

The helper succeeds only when the remaining input starts with `Bytes`; on
success it advances the tokenizer over each byte and returns the updated
context. It returns `none` for an empty byte string or a non-matching prefix.
""".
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

-doc """
Open the extension event, consume through the current line, and close it.

The current byte must be present. Consumption stops after a newline byte or at
end of input. The resulting event covers the consumed line contents.
""".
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

-doc """
Consume the current marker byte as a complete extension event.

This is a convenience for single-byte markers: it enters the extension event,
consumes the current byte, exits the event, and returns the updated context.
""".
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

-doc "Open the extension event for the current hook.".
-spec enter(Context) -> Result when Context :: context(), Result :: result().
enter(
    Context1 = #markdown_extension_parser_context{
        tokenizer = Tokenizer1,
        name = Name
    }
) ->
    Tokenizer2 = markdown_tokenizer:enter(Tokenizer1, Name),
    {ok, Context1#markdown_extension_parser_context{tokenizer = Tokenizer2}}.

-doc "Close the extension event for the current hook.".
-spec exit(Context) -> Result when Context :: context(), Result :: result().
exit(
    Context1 = #markdown_extension_parser_context{
        tokenizer = Tokenizer1,
        name = Name
    }
) ->
    Tokenizer2 = markdown_tokenizer:exit(Tokenizer1, Name),
    {ok, Context1#markdown_extension_parser_context{tokenizer = Tokenizer2}}.

-doc """
Build a parser hook for flow content.

`Module` and `Name` are used to form extension events as
`{extension, Module, Name}`. `Markers` is a non-empty binary containing every
byte that can start this hook. `Start` is called when the tokenizer is in flow
content and its current byte appears in `Markers`.
""".
-spec flow(Module, Name, Markers, Start) -> Hook when
    Module :: module(),
    Name :: atom(),
    Markers :: binary(),
    Start :: start(),
    Hook :: hook().
flow(Module, Name, Markers, Start) ->
    new(flow, Module, Name, Markers, Start).

-doc """
Return whether the current extension event is open.

This checks the top tokenizer stack entry against the event name for the active
hook.
""".
-spec is_open(Context) -> boolean() when Context :: context().
is_open(#markdown_extension_parser_context{
    tokenizer = #markdown_tokenizer{stack = Stack},
    name = Name
}) ->
    markdown_vec:last_option(Stack) =:= {some, Name}.

-doc """
Merge parser marker bytes for a content stream.

The returned binary contains `BaseMarkers` plus marker bytes from registered
hooks for `Content`. Extension markers already present in `BaseMarkers` are not
duplicated, and hook order is preserved for newly added marker bytes.
""".
-spec markers(BaseMarkers, Content, Registry) -> Markers when
    BaseMarkers :: binary(),
    Content :: content(),
    Registry :: markdown_extension_registry:t(),
    Markers :: binary().
markers(BaseMarkers, Content, Registry) ->
    Hooks = markdown_extension_registry:parser_hooks(Registry),
    ExtensionMarkers = collect_markers(Content, Hooks),
    merge_markers(BaseMarkers, ExtensionMarkers).

-doc """
Return the byte at `Offset` from the remaining input.

Offsets are zero-based from the current tokenizer position. The result is
`{some, Byte}` when the offset is available, otherwise `none`.
""".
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

-doc "Return the previously consumed byte, or `none` when there is none.".
-spec previous(Context) -> OptionByte when
    Context :: context(), OptionByte :: markdown_types:option(byte()).
previous(#markdown_extension_parser_context{tokenizer = #markdown_tokenizer{previous = OptionPrevious}}) ->
    OptionPrevious.

-doc "Return the unconsumed input from the current tokenizer offset.".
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

-doc """
Try registered parser hooks for the current tokenizer byte.

Only hooks for `Content` whose marker set contains the current byte are called.
Hooks run in registry order. A hook returning `none` yields to the next matching
hook; a hook returning `{ok, Context}` stops dispatch and returns the updated
tokenizer. If no hook accepts, the result is `none`.
""".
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

-doc "Return whether the remaining input starts with `Prefix`.".
-spec starts_with(Context, Prefix) -> boolean() when Context :: context(), Prefix :: binary().
starts_with(Context, Prefix) when is_binary(Prefix) ->
    Remaining = remaining(Context),
    PrefixSize = byte_size(Prefix),
    PrefixSize =< byte_size(Remaining) andalso binary:part(Remaining, 0, PrefixSize) =:= Prefix.

-doc """
Build a parser hook for text content.

`Module` and `Name` are used to form extension events as
`{extension, Module, Name}`. `Markers` is a non-empty binary containing every
byte that can start this hook. `Start` is called when the tokenizer is in text
content and its current byte appears in `Markers`.
""".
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

-spec marker_matches(Markers, Current) -> boolean() when Markers :: binary(), Current :: byte().
marker_matches(Markers, Current) ->
    binary:match(Markers, <<Current:8>>) =/= nomatch.

-spec merge_markers(BaseMarkers, ExtensionMarkers) -> Markers when
    BaseMarkers :: binary(), ExtensionMarkers :: binary(), Markers :: binary().
merge_markers(BaseMarkers, ExtensionMarkers) ->
    merge_marker_list(binary_to_list(ExtensionMarkers), BaseMarkers).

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
