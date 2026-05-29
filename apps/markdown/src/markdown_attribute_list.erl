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
-module(markdown_attribute_list).
-moduledoc """
Utilities for kramdown-style inline attribute lists.

This module handles the Erlang-local inline attribute-list extension used by
the tokenizer and HTML renderer.  Raw attribute-list data is the bytes inside a
`{: ...}` list, including the leading `:`.  `parse/1` accepts class shortcuts
such as `.warning`, id shortcuts such as `#intro`, and named attributes such as
`data-x=value`.

Class shortcuts append to the `class` attribute with a space separator.  Id
shortcuts set `id`.  Named attributes require an ASCII name whose first byte is
`A..Z`, `a..z`, `0..9`, or `_`, and whose later bytes may also include `-` or
`:`.

Later named attributes replace earlier attributes with the same name, except
that class shortcuts merge with an existing `class`.  Attribute values that
start with a single or double quote are unquoted; a matching trailing quote is
removed when present.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-23", modified => "2026-05-29"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_event.hrl").
-include_lib("markdown/include/markdown_parser.hrl").
-include_lib("markdown/include/markdown_vec.hrl").

%% API
-export([
    collect_after/4,
    collect_text_after/4,
    collect_text_after_extension/3,
    is_text_attribute_space_after_extension/3,
    is_text_attribute_space/4,
    parse/1,
    render/2
]).

%% Types
-type attribute() :: {Name :: binary(), Value :: binary()}.

-export_type([
    attribute/0
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Collect raw attribute-list data after an event at `Index`, if present.

The event at `Index` is skipped as `Name`, followed by one optional
`line_ending` or `blank_line_ending`.  Collection succeeds only when the next
event enters `attribute_flow_list`; the returned binary is the concatenation of
all exited `attribute_list_data` slices inside that list.
""".
-spec collect_after(Events, Bytes, Index, Name) -> OptionAttributeData when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    Index :: markdown_vec:index(),
    Name :: markdown_event:name(),
    OptionAttributeData :: markdown_option:t(binary()).
collect_after(Events = #markdown_vec{}, Bytes, Index, Name) when is_binary(Bytes) ->
    AfterBlock = markdown_util_skip:opt(Events, Index, [Name]),
    AfterLineEnding = markdown_util_skip:opt(Events, AfterBlock, [line_ending, blank_line_ending]),
    case markdown_vec:get_option(Events, AfterLineEnding) of
        {some, #markdown_event{kind = 'enter', name = attribute_flow_list}} ->
            AttributeEnd = markdown_util_skip:opt(Events, AfterLineEnding, [attribute_flow_list]),
            AttributeData = collect_data(Events, Bytes, AfterLineEnding + 1, AttributeEnd, <<>>),
            {some, AttributeData};
        _ ->
            none
    end.

-doc """
Collect raw span attribute-list data directly after an event at `Index`, if
present.

When `Index` already points at an exiting `Name` event, collection starts at
the following event; otherwise the `Name` event pair is skipped first.  A
single intervening `data` or `space_or_tab` event pair is treated as span
attribute spacing only when its bytes are all spaces or tabs and it sits
between the span exit and an `attribute_flow_list` enter event.
""".
-spec collect_text_after(Events, Bytes, Index, Name) -> OptionAttributeData when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    Index :: markdown_vec:index(),
    Name :: markdown_event:name(),
    OptionAttributeData :: markdown_option:t(binary()).
collect_text_after(Events = #markdown_vec{}, Bytes, Index, Name) when is_binary(Bytes) ->
    AfterSpan1 =
        case markdown_vec:get_option(Events, Index) of
            {some, #markdown_event{kind = 'exit', name = Name}} ->
                Index + 1;
            _ ->
                markdown_util_skip:opt(Events, Index, [Name])
        end,
    AfterSpan = skip_text_attribute_space(Events, Bytes, AfterSpan1, Name),
    case markdown_vec:get_option(Events, AfterSpan) of
        {some, #markdown_event{kind = 'enter', name = attribute_flow_list}} ->
            AttributeEnd = markdown_util_skip:opt(Events, AfterSpan, [attribute_flow_list]),
            AttributeData = collect_data(Events, Bytes, AfterSpan + 1, AttributeEnd, <<>>),
            {some, AttributeData};
        _ ->
            none
    end.

-doc """
Collect raw span attribute-list data directly after an extension event.

This is the extension-event variant of `collect_text_after/4`.  It accepts
event names shaped as `{extension, Module, Name}` and applies the same
space-or-tab-only spacing rule before looking for `attribute_flow_list`.
""".
-spec collect_text_after_extension(Events, Bytes, Index) -> OptionAttributeData when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    Index :: markdown_vec:index(),
    OptionAttributeData :: markdown_option:t(binary()).
collect_text_after_extension(Events = #markdown_vec{}, Bytes, Index) when is_binary(Bytes) ->
    AfterSpan1 =
        case markdown_vec:get_option(Events, Index) of
            {some, #markdown_event{kind = 'exit', name = {extension, _Module, _Name}}} ->
                Index + 1;
            {some, #markdown_event{name = ExtensionName = {extension, _Module, _Name}}} ->
                markdown_util_skip:opt(Events, Index, [ExtensionName]);
            _ ->
                Index
        end,
    AfterSpan = skip_text_attribute_space_after_extension(Events, Bytes, AfterSpan1),
    case markdown_vec:get_option(Events, AfterSpan) of
        {some, #markdown_event{kind = 'enter', name = attribute_flow_list}} ->
            AttributeEnd = markdown_util_skip:opt(Events, AfterSpan, [attribute_flow_list]),
            AttributeData = collect_data(Events, Bytes, AfterSpan + 1, AttributeEnd, <<>>),
            {some, AttributeData};
        _ ->
            none
    end.

-doc """
Return true for the spacing token between a span and its text attribute list.

The token at `Index` may be either the enter or exit side of a `data` or
`space_or_tab` event pair.  It is considered attribute-list spacing only when
the previous event exits `Name`, the next event enters `attribute_flow_list`,
and the source bytes contain no characters other than spaces or tabs.
""".
-spec is_text_attribute_space(Events, Bytes, Index, Name) -> boolean() when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    Index :: markdown_vec:index(),
    Name :: markdown_event:name().
is_text_attribute_space(Events = #markdown_vec{}, Bytes, Index, Name) when is_binary(Bytes) ->
    case text_attribute_space_indices(Events, Index) of
        {some, {EnterIndex, ExitIndex}} when EnterIndex > 0 ->
            case {markdown_vec:get_option(Events, EnterIndex - 1), markdown_vec:get_option(Events, ExitIndex + 1)} of
                {
                    {some, #markdown_event{kind = 'exit', name = Name}},
                    {some, #markdown_event{kind = 'enter', name = attribute_flow_list}}
                } ->
                    event_data_is_space_or_tab(Events, Bytes, ExitIndex);
                _ ->
                    false
            end;
        _ ->
            false
    end.

-doc """
Return true for the spacing token between an extension span and its text
attribute list.

The token at `Index` may be either the enter or exit side of a `data` or
`space_or_tab` event pair.  It is considered attribute-list spacing only when
the previous event exits an extension event, the next event enters
`attribute_flow_list`, and the source bytes contain no characters other than
spaces or tabs.
""".
-spec is_text_attribute_space_after_extension(Events, Bytes, Index) -> boolean() when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    Index :: markdown_vec:index().
is_text_attribute_space_after_extension(Events = #markdown_vec{}, Bytes, Index) when is_binary(Bytes) ->
    case text_attribute_space_indices(Events, Index) of
        {some, {EnterIndex, ExitIndex}} when EnterIndex > 0 ->
            case {markdown_vec:get_option(Events, EnterIndex - 1), markdown_vec:get_option(Events, ExitIndex + 1)} of
                {
                    {some, #markdown_event{kind = 'exit', name = {extension, _Module, _Name}}},
                    {some, #markdown_event{kind = 'enter', name = attribute_flow_list}}
                } ->
                    event_data_is_space_or_tab(Events, Bytes, ExitIndex);
                _ ->
                    false
            end;
        _ ->
            false
    end.

-doc """
Parse raw attribute-list data into normalized HTML attributes.

Only binaries beginning with `:` are parsed; all other inputs return `[]`.
After trimming leading and trailing ASCII whitespace, tokens are split on ASCII
space, tab, CR, and LF outside quoted strings.  Backslashes escape the next byte
inside quoted strings.

Recognized tokens are:

* `.class` to append to `class`.
* `#id` to set `id`.
* `name=value` to set a named attribute, splitting at the first `=`.

Empty shortcuts, invalid attribute names, and tokens without `=` are ignored.
Later duplicate names replace earlier values, while class shortcuts append to
an existing `class` value.
""".
-spec parse(AttributeData) -> Attributes when
    AttributeData :: binary(), Attributes :: [attribute()].
parse(<<$:, AttributeData/bytes>>) ->
    Tokens = scan_tokens(trim_ascii(AttributeData)),
    lists:foldl(fun attribute_from_token/2, [], Tokens);
parse(_AttributeData) ->
    [].

-doc """
Render raw attribute-list data as HTML attributes.

The output starts with a leading space for each rendered attribute, suitable
for appending inside an HTML start tag.  Attribute values are HTML-encoded when
`EncodeHtml` is `true`; attribute names are emitted as parsed.
""".
-spec render(AttributeData, EncodeHtml) -> Attributes when
    AttributeData :: binary(), EncodeHtml :: boolean(), Attributes :: binary().
render(AttributeData, EncodeHtml) when is_binary(AttributeData), is_boolean(EncodeHtml) ->
    render_attributes(parse(AttributeData), EncodeHtml, <<>>).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec collect_data(Events, Bytes, Index, End, Acc) -> Acc when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    Index :: markdown_vec:index(),
    End :: markdown_vec:index(),
    Acc :: binary().
collect_data(Events, Bytes, Index, End, Acc) when Index < End ->
    Acc2 =
        case markdown_vec:get(Events, Index) of
            #markdown_event{kind = 'exit', name = attribute_list_data} ->
                Slice = markdown_slice:from_position(Bytes, markdown_position:from_exit_event(Events, Index)),
                <<Acc/bytes, (markdown_slice:as_binary(Slice))/bytes>>;
            _ ->
                Acc
        end,
    collect_data(Events, Bytes, Index + 1, End, Acc2);
collect_data(_Events, _Bytes, _Index, _End, Acc) ->
    Acc.

-spec skip_text_attribute_space(Events, Bytes, Index, Name) -> Index when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    Index :: markdown_vec:index(),
    Name :: markdown_event:name().
skip_text_attribute_space(Events = #markdown_vec{}, Bytes, Index, Name) ->
    case is_text_attribute_space(Events, Bytes, Index, Name) of
        true ->
            Index + 2;
        false ->
            Index
    end.

-spec skip_text_attribute_space_after_extension(Events, Bytes, Index) -> Index when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    Index :: markdown_vec:index().
skip_text_attribute_space_after_extension(Events = #markdown_vec{}, Bytes, Index) ->
    case is_text_attribute_space_after_extension(Events, Bytes, Index) of
        true ->
            Index + 2;
        false ->
            Index
    end.

-spec text_attribute_space_indices(Events, Index) -> OptionIndices when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Index :: markdown_vec:index(),
    OptionIndices :: markdown_option:t({EnterIndex, ExitIndex}),
    EnterIndex :: markdown_vec:index(),
    ExitIndex :: markdown_vec:index().
text_attribute_space_indices(Events = #markdown_vec{}, Index) when Index >= 0 ->
    case markdown_vec:get_option(Events, Index) of
        {some, #markdown_event{kind = 'enter', name = Name}} when Name =:= data orelse Name =:= space_or_tab ->
            case markdown_vec:get_option(Events, Index + 1) of
                {some, #markdown_event{kind = 'exit', name = Name}} ->
                    {some, {Index, Index + 1}};
                _ ->
                    none
            end;
        {some, #markdown_event{kind = 'exit', name = Name}} when
            Index > 0, Name =:= data orelse Name =:= space_or_tab
        ->
            case markdown_vec:get_option(Events, Index - 1) of
                {some, #markdown_event{kind = 'enter', name = Name}} ->
                    {some, {Index - 1, Index}};
                _ ->
                    none
            end;
        _ ->
            none
    end;
text_attribute_space_indices(_Events, _Index) ->
    none.

-spec event_data_is_space_or_tab(Events, Bytes, ExitIndex) -> boolean() when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    ExitIndex :: markdown_vec:index().
event_data_is_space_or_tab(Events = #markdown_vec{}, Bytes, ExitIndex) when is_binary(Bytes) ->
    Slice = markdown_slice:from_position(Bytes, markdown_position:from_exit_event(Events, ExitIndex)),
    data_is_space_or_tab(markdown_slice:as_binary(Slice)).

-spec data_is_space_or_tab(Bytes) -> boolean() when Bytes :: binary().
data_is_space_or_tab(<<C, Rest/bytes>>) when C =:= $\s orelse C =:= $\t ->
    data_is_space_or_tab(Rest);
data_is_space_or_tab(<<>>) ->
    true;
data_is_space_or_tab(_Bytes) ->
    false.

-spec scan_tokens(Bytes) -> Tokens when Bytes :: binary(), Tokens :: [binary()].
scan_tokens(Bytes) ->
    lists:reverse(scan_tokens(Bytes, none, false, [], [])).

-spec scan_tokens(Bytes, Quote, Escaped, Current, Acc) -> Acc when
    Bytes :: binary(),
    Quote :: none | byte(),
    Escaped :: boolean(),
    Current :: [byte()],
    Acc :: [binary()].
scan_tokens(<<>>, _Quote, _Escaped, Current, Acc) ->
    finish_token(Current, Acc);
scan_tokens(<<C, Rest/bytes>>, Quote, true, Current, Acc) ->
    scan_tokens(Rest, Quote, false, [C | Current], Acc);
scan_tokens(<<$\\, Rest/bytes>>, Quote, false, Current, Acc) when Quote =/= none ->
    scan_tokens(Rest, Quote, true, Current, Acc);
scan_tokens(<<C, Rest/bytes>>, none, false, Current, Acc) when
    C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse C =:= $\r
->
    scan_tokens(Rest, none, false, [], finish_token(Current, Acc));
scan_tokens(<<C, Rest/bytes>>, none, false, Current, Acc) when C =:= $" orelse C =:= $' ->
    scan_tokens(Rest, C, false, [C | Current], Acc);
scan_tokens(<<C, Rest/bytes>>, C, false, Current, Acc) when C =:= $" orelse C =:= $' ->
    scan_tokens(Rest, none, false, [C | Current], Acc);
scan_tokens(<<C, Rest/bytes>>, Quote, false, Current, Acc) ->
    scan_tokens(Rest, Quote, false, [C | Current], Acc).

-spec finish_token(Current, Acc) -> Acc when Current :: [byte()], Acc :: [binary()].
finish_token([], Acc) ->
    Acc;
finish_token(Current, Acc) ->
    [erlang:list_to_binary(lists:reverse(Current)) | Acc].

-spec attribute_from_token(Token, Attributes) -> Attributes when
    Token :: binary(), Attributes :: [attribute()].
attribute_from_token(<<$., Class/bytes>>, Attributes) when Class =/= <<>> ->
    append_class(Class, Attributes);
attribute_from_token(<<$#, Id/bytes>>, Attributes) when Id =/= <<>> ->
    put_attribute(<<"id">>, Id, Attributes);
attribute_from_token(Token, Attributes) ->
    case binary:split(Token, <<"=">>) of
        [Key, Value] ->
            case is_name(Key) of
                true ->
                    put_attribute(Key, unquote_value(Value), Attributes);
                false ->
                    Attributes
            end;
        _ ->
            Attributes
    end.

-spec append_class(Class, Attributes) -> Attributes when
    Class :: binary(), Attributes :: [attribute()].
append_class(Class, Attributes) ->
    case take_attribute(<<"class">>, Attributes, []) of
        {none, Attributes2} ->
            put_attribute(<<"class">>, Class, Attributes2);
        {{some, Existing}, Attributes2} ->
            put_attribute(<<"class">>, <<Existing/bytes, " ", Class/bytes>>, Attributes2)
    end.

-spec put_attribute(Key, Value, Attributes) -> Attributes when
    Key :: binary(), Value :: binary(), Attributes :: [attribute()].
put_attribute(Key, Value, Attributes) ->
    {_OptionExisting, Attributes2} = take_attribute(Key, Attributes, []),
    Attributes2 ++ [{Key, Value}].

-spec take_attribute(Key, Attributes, Acc) -> {OptionValue, Attributes} when
    Key :: binary(),
    Attributes :: [attribute()],
    Acc :: [attribute()],
    OptionValue :: markdown_option:t(binary()).
take_attribute(Key, [{Key, Value} | Rest], Acc) ->
    {{some, Value}, lists:reverse(Acc) ++ Rest};
take_attribute(Key, [Attribute | Rest], Acc) ->
    take_attribute(Key, Rest, [Attribute | Acc]);
take_attribute(_Key, [], Acc) ->
    {none, lists:reverse(Acc)}.

-spec unquote_value(Value) -> Unquoted when Value :: binary(), Unquoted :: binary().
unquote_value(<<Quote, Rest/bytes>>) when Quote =:= $" orelse Quote =:= $' ->
    Size = byte_size(Rest),
    case Size > 0 andalso binary:at(Rest, Size - 1) =:= Quote of
        true ->
            binary:part(Rest, 0, Size - 1);
        false ->
            Rest
    end;
unquote_value(Value) ->
    Value.

-spec render_attributes(Attributes, EncodeHtml, Acc) -> Acc when
    Attributes :: [attribute()], EncodeHtml :: boolean(), Acc :: binary().
render_attributes([{Key, Value} | Rest], EncodeHtml, Acc) ->
    EncodedValue = markdown_util_encode:encode(Value, EncodeHtml),
    render_attributes(Rest, EncodeHtml, <<Acc/bytes, " ", Key/bytes, "=\"", EncodedValue/bytes, "\"">>);
render_attributes([], _EncodeHtml, Acc) ->
    Acc.

-spec trim_ascii(Bytes) -> Trimmed when Bytes :: binary(), Trimmed :: binary().
trim_ascii(Bytes) ->
    trim_ascii_left(trim_ascii_right(Bytes)).

-spec trim_ascii_left(Bytes) -> Trimmed when Bytes :: binary(), Trimmed :: binary().
trim_ascii_left(<<C, Rest/bytes>>) when C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse C =:= $\r ->
    trim_ascii_left(Rest);
trim_ascii_left(Bytes) ->
    Bytes.

-spec trim_ascii_right(Bytes) -> Trimmed when Bytes :: binary(), Trimmed :: binary().
trim_ascii_right(Bytes) when byte_size(Bytes) > 0 ->
    LastIndex = byte_size(Bytes) - 1,
    case binary:at(Bytes, LastIndex) of
        C when C =:= $\s orelse C =:= $\t orelse C =:= $\n orelse C =:= $\r ->
            trim_ascii_right(binary:part(Bytes, 0, LastIndex));
        _ ->
            Bytes
    end;
trim_ascii_right(Bytes) ->
    Bytes.

-spec is_name(Name) -> boolean() when Name :: binary().
is_name(<<C, Rest/bytes>>) ->
    is_name_start(C) andalso is_name_rest(Rest);
is_name(<<>>) ->
    false.

-spec is_name_start(C) -> boolean() when C :: byte().
is_name_start(C) ->
    (C >= $a andalso C =< $z) orelse (C >= $A andalso C =< $Z) orelse (C >= $0 andalso C =< $9) orelse C =:= $_.

-spec is_name_rest(Rest) -> boolean() when Rest :: binary().
is_name_rest(<<C, Rest/bytes>>) ->
    (is_name_start(C) orelse C =:= $- orelse C =:= $:) andalso is_name_rest(Rest);
is_name_rest(<<>>) ->
    true.
