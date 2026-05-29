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
-module(markdown_construct_attribute_list_flow).
-moduledoc """
Flow attribute lists attach attributes to the preceding block construct.

This construct is enabled by
`#markdown_construct_options.attribute_list_flow` and recognizes an
attribute list after optional indentation, such as:

```markdown
Paragraph
{.lead}
```

Only the block-level wrapper is handled here. The `{...}` payload is
parsed by `markdown_construct_partial_attribute_list`, with
`attribute_flow_list` stored in `#markdown_tokenize_state.token_1` so the
shared tokenizer emits the flow token.

The opening `{` is accepted only when `can_associate/1` finds a preceding
non-line-ending event after the current line ending. This prevents an
attribute list from standing alone, and also prevents consecutive flow
attribute lists from being associated with each other. After the payload,
only space or tab may appear before end of line or end of file.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2025-03-04", modified => "2025-03-04"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_const.hrl").
-include_lib("markdown/include/markdown_parser.hrl").

%% API
-export([
    start/1,
    before/1,
    'after'/1
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Start of attribute list (flow).

```markdown
> | {.red}
    ^
```
""".
-spec start(Tokenizer) -> {Tokenizer, State} when Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
start(
    Tokenizer1 = #markdown_tokenizer{
        current = {some, Current},
        parse_state = #markdown_parse_state{
            options = #markdown_parse_options{
                constructs = #markdown_construct_options{attribute_list_flow = true, code_indented = CodeIndented}
            }
        }
    }
) ->
    TokenizeState2 = (Tokenizer1#markdown_tokenizer.tokenize_state)#markdown_tokenize_state{
        token_1 = attribute_flow_list
    },
    Tokenizer2 = Tokenizer1#markdown_tokenizer{tokenize_state = TokenizeState2},
    case Current of
        C when C =:= $\t orelse C =:= $\s ->
            Tokenizer3 = markdown_tokenizer:attempt(
                Tokenizer2,
                markdown_state:next(attribute_list_flow_before),
                markdown_state:nok()
            ),
            MaxIndent =
                case CodeIndented of
                    true ->
                        ?TAB_SIZE - 1;
                    false ->
                        infinity
                end,
            {Tokenizer4, SpaceOrTabState} = markdown_construct_partial_space_or_tab:space_or_tab_min_max(
                Tokenizer3, 0, MaxIndent
            ),
            State = markdown_state:retry(SpaceOrTabState),
            {Tokenizer4, State};
        _ ->
            State = markdown_state:retry(attribute_list_flow_before),
            {Tokenizer2, State}
    end;
start(Tokenizer = #markdown_tokenizer{}) ->
    State = markdown_state:nok(),
    {Tokenizer, State}.

-doc """
After optional whitespace, before attribute list.

```markdown
> | {.red}
    ^
```
""".
-spec before(Tokenizer) -> {Tokenizer, State} when Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
before(Tokenizer1 = #markdown_tokenizer{current = {some, Current}, events = Events}) when Current =:= ${ ->
    case can_associate(Events) of
        true ->
            before_associated(Tokenizer1);
        false ->
            State = markdown_state:nok(),
            {Tokenizer1, State}
    end;
before(Tokenizer = #markdown_tokenizer{}) ->
    State = markdown_state:nok(),
    {Tokenizer, State}.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec before_associated(Tokenizer) -> {Tokenizer, State} when
    Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
before_associated(Tokenizer1 = #markdown_tokenizer{}) ->
    Tokenizer2 = Tokenizer1#markdown_tokenizer{concrete = true},
    Tokenizer3 = markdown_tokenizer:attempt(
        Tokenizer2,
        markdown_state:next(attribute_list_flow_after),
        markdown_state:nok()
    ),
    State = markdown_state:retry(attribute_list_start),
    {Tokenizer3, State}.

-spec can_associate(Events) -> boolean() when Events :: markdown_vec:t(markdown_event:t()).
can_associate(Events) ->
    Size = markdown_vec:size(Events),
    Size > 0 andalso
        case markdown_vec:get(Events, Size - 1) of
            #markdown_event{kind = exit, name = Name} when Name =:= line_ending orelse Name =:= blank_line_ending ->
                has_association_event(Events, Size - 2);
            _ ->
                false
        end.

-spec has_association_event(Events, Index) -> boolean() when
    Events :: markdown_vec:t(markdown_event:t()), Index :: integer().
has_association_event(_Events, Index) when Index < 0 ->
    false;
has_association_event(Events, Index) ->
    case markdown_vec:get(Events, Index) of
        #markdown_event{name = Name} when Name =:= line_ending orelse Name =:= blank_line_ending ->
            has_association_event(Events, Index - 1);
        #markdown_event{name = attribute_flow_list} ->
            false;
        #markdown_event{} ->
            true
    end.

-doc """
After attribute list.

```markdown
> | {.red}
         ^
```
""".
-spec 'after'(Tokenizer) -> {Tokenizer, State} when Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
'after'(Tokenizer1 = #markdown_tokenizer{current = {some, Current}}) when Current =:= $\t orelse Current =:= $\s ->
    OkState = markdown_state:next(attribute_list_flow_after),
    NokState = markdown_state:nok(),
    Tokenizer2 = markdown_tokenizer:attempt(Tokenizer1, OkState, NokState),
    {Tokenizer3, SpaceOrTabState} = markdown_construct_partial_space_or_tab:space_or_tab(Tokenizer2),
    State = markdown_state:retry(SpaceOrTabState),
    {Tokenizer3, State};
'after'(Tokenizer = #markdown_tokenizer{current = Current}) when Current =:= none orelse Current =:= {some, $\n} ->
    State = markdown_state:ok(),
    {Tokenizer, State};
'after'(Tokenizer = #markdown_tokenizer{}) ->
    State = markdown_state:nok(),
    {Tokenizer, State}.
