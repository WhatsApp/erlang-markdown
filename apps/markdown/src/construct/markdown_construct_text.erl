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
-module(markdown_construct_text).
-moduledoc """
The text content type.

**Text** contains phrasing content such as
attention (emphasis, GFM strikethrough, strong), raw text (code text or math
text), and actual text.

The constructs found in text are:

*   `markdown_construct_attention` (emphasis, GFM strikethrough, strong)
*   `markdown_construct_autolink`
*   `markdown_construct_character_escape`
*   `markdown_construct_character_reference`
*   `markdown_construct_raw_text` (code text, math text)
*   `markdown_construct_gfm_label_start_footnote`
*   `markdown_construct_gfm_task_list_item_check`
*   `markdown_construct_hard_break_escape`
*   `markdown_construct_html_text`
*   `markdown_construct_label_start_image`
*   `markdown_construct_label_start_link`
*   `markdown_construct_label_end`
*   `markdown_construct_mdx_expression_text`
*   `markdown_construct_mdx_jsx_text`

> 👉 **Note**: for performance reasons, hard break (trailing) is formed by
> `markdown_construct_partial_whitespace`.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2025-03-04", modified => "2025-03-04"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_const.hrl").
-include_lib("markdown/include/markdown_parser.hrl").
-include_lib("markdown/include/markdown_vec.hrl").

%% API
-export([
    start/1,
    before/1,
    before_html/1,
    before_mdx_jsx/1,
    before_hard_break_escape/1,
    before_label_start_link/1,
    before_data/1,
    resolve/1
]).

%% Macros
%% erlfmt-ignore
-define(MARKERS, <<
    "!",  %% `label_start_image`
    "$",  %% `raw_text` (math (text))
    "&",  %% `character_reference`
    "*",  %% `attention` (emphasis, strong)
    "<",  %% `autolink`, `html_text`, `mdx_jsx_text`
    "H",  %% `gfm_autolink_literal` (`protocol` kind)
    "W",  %% `gfm_autolink_literal` (`www.` kind)
    "[",  %% `label_start_link`
    "\\", %% `character_escape`, `hard_break_escape`
    "]",  %% `label_end`, `gfm_label_start_footnote`
    "_",  %% `attention` (emphasis, strong)
    "`",  %% `raw_text` (code (text))
    "h",  %% `gfm_autolink_literal` (`protocol` kind)
    "w",  %% `gfm_autolink_literal` (`www.` kind)
    "{",  %% `mdx_expression_text`
    "~"   %% `attention` (gfm strikethrough)
>>).

%% erlfmt-ignore
-define(MARKERS_WITHOUT_GFM_AUTOLINK_LITERAL, <<
    "!",  %% `label_start_image`
    "$",  %% `raw_text` (math (text))
    "&",  %% `character_reference`
    "*",  %% `attention` (emphasis, strong)
    "<",  %% `autolink`, `html_text`, `mdx_jsx_text`
    "[",  %% `label_start_link`
    "\\", %% `character_escape`, `hard_break_escape`
    "]",  %% `label_end`, `gfm_label_start_footnote`
    "_",  %% `attention` (emphasis, strong)
    "`",  %% `raw_text` (code (text))
    "{",  %% `mdx_expression_text`
    "~"   %% `attention` (gfm strikethrough)
>>).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Start of text.

There is a slightly weird case where task list items have their check at
the start of the first paragraph.
So we start by checking for that.

```markdown
> | abc
    ^
```
""".
-spec start(Tokenizer) -> {Tokenizer, State} when Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
start(
    Tokenizer1 = #markdown_tokenizer{
        parse_state = #markdown_parse_state{options = #markdown_parse_options{extensions = Extensions}},
        tokenize_state = TokenizeState1 = #markdown_tokenize_state{text_inside_label = TextInsideLabel}
    }
) ->
    BaseMarkers =
        case TextInsideLabel of
            true -> ?MARKERS_WITHOUT_GFM_AUTOLINK_LITERAL;
            false -> ?MARKERS
        end,
    Markers = markdown_extension_parser:markers(BaseMarkers, text, Extensions),
    TokenizeState2 = TokenizeState1#markdown_tokenize_state{markers = Markers},
    Tokenizer2 = Tokenizer1#markdown_tokenizer{tokenize_state = TokenizeState2},
    Tokenizer3 = markdown_tokenizer:attempt(
        Tokenizer2,
        markdown_state:next(text_before),
        markdown_state:next(text_before)
    ),
    State = markdown_state:retry(gfm_task_list_item_check_start),
    {Tokenizer3, State}.

-doc """
Before text.

```markdown
> | abc
    ^
```
""".
-spec before(Tokenizer) -> {Tokenizer, State} when Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
before(Tokenizer1 = #markdown_tokenizer{current = none}) ->
    Tokenizer2 = markdown_tokenizer:register_resolver(Tokenizer1, data),
    Tokenizer3 = markdown_tokenizer:register_resolver(Tokenizer2, text),
    State = markdown_state:ok(),
    {Tokenizer3, State};
before(Tokenizer1 = #markdown_tokenizer{current = {some, $!}}) ->
    Tokenizer2 = markdown_tokenizer:attempt(
        Tokenizer1,
        markdown_state:next(text_before),
        markdown_state:next(text_before_data)
    ),
    State = markdown_state:retry(label_start_image_start),
    {Tokenizer2, State};
%% raw (text) (code (text), math (text))
before(Tokenizer1 = #markdown_tokenizer{current = {some, Current}}) when Current =:= $$ orelse Current =:= $` ->
    case markdown_extension_parser:start(text, Tokenizer1) of
        {ok, Tokenizer2} ->
            State = markdown_state:next(text_before),
            {Tokenizer2, State};
        none ->
            Tokenizer2 = markdown_tokenizer:attempt(
                Tokenizer1,
                markdown_state:next(text_before),
                markdown_state:next(text_before_data)
            ),
            State = markdown_state:retry(raw_text_start),
            {Tokenizer2, State}
    end;
before(Tokenizer1 = #markdown_tokenizer{current = {some, $&}}) ->
    Tokenizer2 = markdown_tokenizer:attempt(
        Tokenizer1,
        markdown_state:next(text_before),
        markdown_state:next(text_before_data)
    ),
    State = markdown_state:retry(character_reference_start),
    {Tokenizer2, State};
%% attention (emphasis, gfm strikethrough, strong)
before(Tokenizer1 = #markdown_tokenizer{current = {some, Current}}) when
    Current =:= $* orelse Current =:= $_ orelse Current =:= $~
->
    Tokenizer2 = markdown_tokenizer:attempt(
        Tokenizer1,
        markdown_state:next(text_before),
        markdown_state:next(text_before_data)
    ),
    State = markdown_state:retry(attention_start),
    {Tokenizer2, State};
%% `autolink`, `html_text` (order does not matter), `mdx_jsx_text` (order matters).
before(Tokenizer1 = #markdown_tokenizer{current = {some, $<}}) ->
    Tokenizer2 = markdown_tokenizer:attempt(
        Tokenizer1,
        markdown_state:next(text_before),
        markdown_state:next(text_before_html)
    ),
    State = markdown_state:retry(autolink_start),
    {Tokenizer2, State};
before(
    Tokenizer1 = #markdown_tokenizer{
        current = {some, Current}, tokenize_state = #markdown_tokenize_state{text_inside_label = false}
    }
) when Current =:= $H orelse Current =:= $h ->
    Tokenizer2 = markdown_tokenizer:attempt(
        Tokenizer1,
        markdown_state:next(text_before),
        markdown_state:next(text_before_data)
    ),
    State = markdown_state:retry(gfm_autolink_literal_protocol_start),
    {Tokenizer2, State};
before(
    Tokenizer1 = #markdown_tokenizer{
        current = {some, Current}, tokenize_state = #markdown_tokenize_state{text_inside_label = false}
    }
) when Current =:= $W orelse Current =:= $w ->
    Tokenizer2 = markdown_tokenizer:attempt(
        Tokenizer1,
        markdown_state:next(text_before),
        markdown_state:next(text_before_data)
    ),
    State = markdown_state:retry(gfm_autolink_literal_www_start),
    {Tokenizer2, State};
before(Tokenizer1 = #markdown_tokenizer{current = {some, Current}}) when Current =:= $[ ->
    Tokenizer2 = markdown_tokenizer:attempt(
        Tokenizer1,
        markdown_state:next(text_before),
        markdown_state:next(text_before_label_start_link)
    ),
    State = markdown_state:retry(gfm_label_start_footnote_start),
    {Tokenizer2, State};
before(Tokenizer1 = #markdown_tokenizer{current = {some, Current}}) when Current =:= $\\ ->
    Tokenizer2 = markdown_tokenizer:attempt(
        Tokenizer1,
        markdown_state:next(text_before),
        markdown_state:next(text_before_hard_break_escape)
    ),
    State = markdown_state:retry(character_escape_start),
    {Tokenizer2, State};
before(Tokenizer1 = #markdown_tokenizer{current = {some, Current}}) when Current =:= $] ->
    Tokenizer2 = markdown_tokenizer:attempt(
        Tokenizer1,
        markdown_state:next(text_before),
        markdown_state:next(text_before_data)
    ),
    State = markdown_state:retry(label_end_start),
    {Tokenizer2, State};
before(Tokenizer1 = #markdown_tokenizer{current = {some, Current}}) when Current =:= ${ ->
    case maybe_attribute_list_text(Tokenizer1) of
        {some, Tokenizer2} ->
            Tokenizer3 = markdown_tokenizer:attempt(
                Tokenizer2,
                markdown_state:next(text_before),
                markdown_state:next(text_before_data)
            ),
            State = markdown_state:retry(attribute_list_start),
            {Tokenizer3, State};
        none ->
            Tokenizer2 = markdown_tokenizer:attempt(
                Tokenizer1,
                markdown_state:next(text_before),
                markdown_state:next(text_before_data)
            ),
            State = markdown_state:retry(mdx_expression_text_start),
            {Tokenizer2, State}
    end;
before(Tokenizer1 = #markdown_tokenizer{}) ->
    case markdown_extension_parser:start(text, Tokenizer1) of
        {ok, Tokenizer2} ->
            State = markdown_state:next(text_before),
            {Tokenizer2, State};
        none ->
            State = markdown_state:retry(text_before_data),
            {Tokenizer1, State}
    end.

-doc """
Before html (text).

At `<`, which wasn't an autolink.

```markdown
> | a <b>
      ^
```
""".
-spec before_html(Tokenizer) -> {Tokenizer, State} when
    Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
before_html(Tokenizer1) ->
    Tokenizer2 = markdown_tokenizer:attempt(
        Tokenizer1,
        markdown_state:next(text_before),
        markdown_state:next(text_before_mdx_jsx)
    ),
    State = markdown_state:retry(html_text_start),
    {Tokenizer2, State}.

-doc """
Before mdx jsx (text).

At `<`, which wasn't an autolink or html.

```markdown
> | a <b>
      ^
```
""".
-spec before_mdx_jsx(Tokenizer) -> {Tokenizer, State} when
    Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
before_mdx_jsx(Tokenizer1) ->
    Tokenizer2 = markdown_tokenizer:attempt(
        Tokenizer1,
        markdown_state:next(text_before),
        markdown_state:next(text_before_data)
    ),
    State = markdown_state:retry(mdx_jsx_text_start),
    {Tokenizer2, State}.

-doc """
Before hard break escape.

At `\\`, which wasn't a character escape.

```markdown
> | a \\␊
      ^
```
""".
-spec before_hard_break_escape(Tokenizer) -> {Tokenizer, State} when
    Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
before_hard_break_escape(Tokenizer1) ->
    Tokenizer2 = markdown_tokenizer:attempt(
        Tokenizer1,
        markdown_state:next(text_before),
        markdown_state:next(text_before_data)
    ),
    State = markdown_state:retry(hard_break_escape_start),
    {Tokenizer2, State}.

-doc """
Before label start (link).

At `[`, which wasn't a GFM label start (footnote).

```markdown
> | [a](b)
    ^
```
""".
-spec before_label_start_link(Tokenizer) -> {Tokenizer, State} when
    Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
before_label_start_link(Tokenizer1) ->
    Tokenizer2 = markdown_tokenizer:attempt(
        Tokenizer1,
        markdown_state:next(text_before),
        markdown_state:next(text_before_data)
    ),
    State = markdown_state:retry(label_start_link_start),
    {Tokenizer2, State}.

-doc """
Before data.

```markdown
> | a
    ^
```
""".
-spec before_data(Tokenizer) -> {Tokenizer, State} when
    Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
before_data(Tokenizer1) ->
    Tokenizer2 = markdown_tokenizer:attempt(
        Tokenizer1,
        markdown_state:next(text_before),
        markdown_state:nok()
    ),
    State = markdown_state:retry(data_start),
    {Tokenizer2, State}.

-doc """
Resolve whitespace.
""".
-spec resolve(Tokenizer) -> {Tokenizer, Result} when
    Tokenizer :: markdown_tokenizer:t(),
    Result :: {ok, OptionSubresult} | {error, Message},
    OptionSubresult :: markdown_types:option(Subresult),
    Subresult :: markdown_subresult:t(),
    Message :: markdown_message:t().
resolve(
    Tokenizer1 = #markdown_tokenizer{
        parse_state = #markdown_parse_state{
            options = #markdown_parse_options{
                constructs = #markdown_construct_options{
                    gfm_autolink_literal = GfmAutolinkLiteral,
                    hard_break_trailing = HardBreakTrailing
                }
            }
        },
        tokenize_state = #markdown_tokenize_state{text_inside_label = TextInsideLabel}
    }
) ->
    % io:format("\n\n[~w] BEFORE text:resolve\n\n~ts\n\n", [
    %     markdown:counter_get(), markdown_debug:rust_debug_string(Tokenizer1)
    % ]),
    Tokenizer2 = markdown_construct_partial_whitespace:resolve_whitespace(
        Tokenizer1, HardBreakTrailing, not TextInsideLabel
    ),
    Tokenizer3 =
        case GfmAutolinkLiteral andalso not TextInsideLabel of
            true ->
                markdown_construct_gfm_autolink_literal:resolve(Tokenizer2);
            false ->
                Tokenizer2
        end,
    #markdown_tokenizer{events = Events3, map = EditMap3} = Tokenizer3,
    {EditMap4, Events4} = markdown_edit_map:consume(EditMap3, Events3),
    Tokenizer4 = Tokenizer3#markdown_tokenizer{events = Events4, map = EditMap4},
    % io:format("\n\n[~w] AFTER text:resolve\n\n~ts\n\n", [
    %     markdown:counter_get(), markdown_debug:rust_debug_string(Tokenizer4)
    % ]),
    {Tokenizer4, {ok, none}}.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec maybe_attribute_list_text(Tokenizer) -> OptionTokenizer when
    Tokenizer :: markdown_tokenizer:t(),
    OptionTokenizer :: markdown_option:t(markdown_tokenizer:t()).
maybe_attribute_list_text(
    Tokenizer1 = #markdown_tokenizer{
        events = Events,
        parse_state = #markdown_parse_state{
            bytes = Bytes,
            options = #markdown_parse_options{
                constructs = #markdown_construct_options{attribute_list_text = true}
            }
        },
        tokenize_state = TokenizeState1 = #markdown_tokenize_state{labels = Labels}
    }
) ->
    case
        attribute_list_text_follows_code(Events, Bytes) orelse
            attribute_list_text_follows_link(Events, Bytes, Labels) orelse
            attribute_list_text_follows_image(Events, Bytes, Labels) orelse
            attribute_list_text_follows_extension(Events, Bytes)
    of
        true ->
            TokenizeState2 = TokenizeState1#markdown_tokenize_state{token_1 = attribute_flow_list},
            Tokenizer2 = Tokenizer1#markdown_tokenizer{tokenize_state = TokenizeState2},
            {some, Tokenizer2};
        false ->
            none
    end;
maybe_attribute_list_text(_Tokenizer) ->
    none.

%% @private
-spec attribute_list_text_follows_code(Events, Bytes) -> boolean() when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary().
attribute_list_text_follows_code(Events = #markdown_vec{size = Size}, Bytes) when Size > 0, is_binary(Bytes) ->
    attribute_list_text_follows_code_at(Events, Bytes, Size - 1);
attribute_list_text_follows_code(_Events, _Bytes) ->
    false.

%% @private
-spec attribute_list_text_follows_code_at(Events, Bytes, Index) -> boolean() when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    Index :: markdown_vec:index().
attribute_list_text_follows_code_at(Events = #markdown_vec{}, Bytes, Index) ->
    case markdown_vec:get_option(Events, Index) of
        {some, #markdown_event{kind = 'exit', name = code_text}} ->
            true;
        {some, #markdown_event{kind = 'exit', name = data}} when Index >= 2 ->
            case attribute_list_space_data(Events, Bytes, Index) of
                true ->
                    attribute_list_text_follows_code_at(Events, Bytes, Index - 2);
                false ->
                    false
            end;
        _ ->
            false
    end.

%% @private
-spec attribute_list_text_follows_link(Events, Bytes, Labels) -> boolean() when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    Labels :: markdown_vec:t(Label),
    Label :: markdown_label:t().
attribute_list_text_follows_link(Events = #markdown_vec{size = Size}, Bytes, Labels = #markdown_vec{}) when
    Size > 0, is_binary(Bytes)
->
    attribute_list_text_follows_link_at(Events, Bytes, Labels, Size - 1);
attribute_list_text_follows_link(_Events, _Bytes, _Labels) ->
    false.

%% @private
-spec attribute_list_text_follows_image(Events, Bytes, Labels) -> boolean() when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    Labels :: markdown_vec:t(Label),
    Label :: markdown_label:t().
attribute_list_text_follows_image(Events = #markdown_vec{size = Size}, Bytes, Labels = #markdown_vec{}) when
    Size > 0, is_binary(Bytes)
->
    attribute_list_text_follows_image_at(Events, Bytes, Labels, Size - 1);
attribute_list_text_follows_image(_Events, _Bytes, _Labels) ->
    false.

%% @private
-spec attribute_list_text_follows_extension(Events, Bytes) -> boolean() when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary().
attribute_list_text_follows_extension(Events = #markdown_vec{size = Size}, Bytes) when Size > 0, is_binary(Bytes) ->
    attribute_list_text_follows_extension_at(Events, Bytes, Size - 1);
attribute_list_text_follows_extension(_Events, _Bytes) ->
    false.

%% @private
-spec attribute_list_text_follows_image_at(Events, Bytes, Labels, Index) -> boolean() when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    Labels :: markdown_vec:t(Label),
    Label :: markdown_label:t(),
    Index :: markdown_vec:index().
attribute_list_text_follows_image_at(Events = #markdown_vec{}, Bytes, Labels = #markdown_vec{}, Index) ->
    case markdown_vec:get_option(Events, Index) of
        {some, #markdown_event{kind = 'exit', name = image}} ->
            true;
        {some, #markdown_event{kind = 'exit', name = resource}} ->
            attribute_list_text_follows_image_label(Labels);
        {some, #markdown_event{kind = 'exit', name = label_end}} ->
            attribute_list_text_follows_image_label(Labels);
        {some, #markdown_event{kind = 'exit', name = reference}} ->
            attribute_list_text_follows_image_label(Labels);
        {some, #markdown_event{kind = 'exit', name = data}} when Index >= 2 ->
            case attribute_list_space_data(Events, Bytes, Index) of
                true ->
                    attribute_list_text_follows_spaced_image_at(Events, Bytes, Labels, Index - 2);
                false ->
                    false
            end;
        _ ->
            false
    end.

%% @private
-spec attribute_list_text_follows_image_label(Labels) -> boolean() when
    Labels :: markdown_vec:t(Label),
    Label :: markdown_label:t().
attribute_list_text_follows_image_label(Labels = #markdown_vec{}) ->
    case markdown_vec:last_option(Labels) of
        {some, #markdown_label{kind = image}} ->
            true;
        _ ->
            false
    end.

%% @private
-spec attribute_list_text_follows_spaced_image_at(Events, Bytes, Labels, Index) -> boolean() when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    Labels :: markdown_vec:t(Label),
    Label :: markdown_label:t(),
    Index :: markdown_vec:index().
attribute_list_text_follows_spaced_image_at(Events = #markdown_vec{}, Bytes, Labels = #markdown_vec{}, Index) ->
    case markdown_vec:get_option(Events, Index) of
        {some, #markdown_event{kind = 'exit', name = image}} ->
            true;
        {some, #markdown_event{kind = 'exit', name = resource}} ->
            attribute_list_text_follows_image_label(Labels);
        {some, #markdown_event{kind = 'exit', name = data}} when Index >= 2 ->
            case attribute_list_space_data(Events, Bytes, Index) of
                true ->
                    attribute_list_text_follows_spaced_image_at(Events, Bytes, Labels, Index - 2);
                false ->
                    false
            end;
        _ ->
            false
    end.

%% @private
-spec attribute_list_text_follows_extension_at(Events, Bytes, Index) -> boolean() when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    Index :: markdown_vec:index().
attribute_list_text_follows_extension_at(Events = #markdown_vec{}, Bytes, Index) ->
    case markdown_vec:get_option(Events, Index) of
        {some, #markdown_event{kind = 'exit', name = {extension, _Module, _Name}}} ->
            true;
        {some, #markdown_event{kind = 'exit', name = data}} when Index >= 2 ->
            case attribute_list_space_data(Events, Bytes, Index) of
                true ->
                    attribute_list_text_follows_extension_at(Events, Bytes, Index - 2);
                false ->
                    false
            end;
        _ ->
            false
    end.

%% @private
-spec attribute_list_text_follows_link_at(Events, Bytes, Labels, Index) -> boolean() when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    Labels :: markdown_vec:t(Label),
    Label :: markdown_label:t(),
    Index :: markdown_vec:index().
attribute_list_text_follows_link_at(Events = #markdown_vec{}, Bytes, Labels = #markdown_vec{}, Index) ->
    case markdown_vec:get_option(Events, Index) of
        {some, #markdown_event{kind = 'exit', name = link}} ->
            true;
        {some, #markdown_event{kind = 'exit', name = resource}} ->
            case markdown_vec:last_option(Labels) of
                {some, #markdown_label{kind = link}} ->
                    true;
                _ ->
                    false
            end;
        {some, #markdown_event{kind = 'exit', name = data}} when Index >= 2 ->
            case attribute_list_space_data(Events, Bytes, Index) of
                true ->
                    attribute_list_text_follows_link_at(Events, Bytes, Labels, Index - 2);
                false ->
                    false
            end;
        _ ->
            false
    end.

%% @private
-spec attribute_list_space_data(Events, Bytes, ExitIndex) -> boolean() when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Bytes :: binary(),
    ExitIndex :: markdown_vec:index().
attribute_list_space_data(Events = #markdown_vec{}, Bytes, ExitIndex) when is_binary(Bytes) ->
    case markdown_vec:get_option(Events, ExitIndex - 1) of
        {some, #markdown_event{kind = 'enter', name = data}} ->
            Slice = markdown_slice:from_position(Bytes, markdown_position:from_exit_event(Events, ExitIndex)),
            attribute_list_space_data(markdown_slice:as_binary(Slice));
        _ ->
            false
    end.

%% @private
-spec attribute_list_space_data(Bytes) -> boolean() when Bytes :: binary().
attribute_list_space_data(<<C, Rest/bytes>>) when C =:= $\s orelse C =:= $\t ->
    attribute_list_space_data(Rest);
attribute_list_space_data(<<>>) ->
    true;
attribute_list_space_data(_Bytes) ->
    false.
