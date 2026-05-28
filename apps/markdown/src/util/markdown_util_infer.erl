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
-module(markdown_util_infer).
-moduledoc """
Infer things from events.

Used to share between `to_html` and `to_mdast`.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2025-03-04", modified => "2025-03-04"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_parser.hrl").
-include_lib("markdown/include/markdown_util.hrl").
-include_lib("markdown/include/markdown_vec.hrl").

-include_lib("stdlib/include/assert.hrl").

%% API
-export([
    gfm_table_align/2,
    list_looseness/1,
    maybe_cache_list_looseness/3,
    list_loose_with_cache/4,
    list_item_loose_with_cache/3,
    cached_list_loose/3,
    cached_list_item_loose/2,
    list_loose/3,
    list_item_loose/2
]).

%% Types
-type list_looseness() :: {
    list_looseness,
    #{markdown_vec:index() => boolean()},
    #{markdown_vec:index() => boolean()},
    #{markdown_vec:index() => boolean()}
}.
-type list_looseness_frame() ::
    {other, markdown_event:name()}
    | {list, markdown_vec:index(), markdown_event:name(), boolean(), boolean()}
    | {list_item, markdown_vec:index(), boolean()}.

-define(LIST_LOOSENESS_CACHE_MIN_DEPTH, 8).

-export_type([
    list_looseness/0
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Figure out the alignment of a GFM table.
""".
-spec gfm_table_align(Events, Index) -> Align when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Index :: markdown_vec:index(),
    Align :: markdown_vec:t(AlignKind),
    AlignKind :: markdown_align_kind:t().
gfm_table_align(Events = #markdown_vec{}, Index) when
    Index >= 0 andalso Index < ?markdown_vec_size(Events)
->
    %% BEGIN: assertions
    ?assert((markdown_vec:get(Events, Index))#markdown_event.name =:= gfm_table, "expected table"),
    %% END: assertions
    gfm_table_align_loop(Events, Index, markdown_vec:new()).

-doc """
Infer list and list-item looseness in a single event pass.
""".
-spec list_looseness(Events) -> Looseness when
    Events :: markdown_vec:t(markdown_event:t()),
    Looseness :: list_looseness().
list_looseness(Events = #markdown_vec{}) ->
    {ListLoose, ListLooseWithItems, ListItemLoose} = list_looseness_loop(Events, 0, [], #{}, #{}, #{}),
    {list_looseness, ListLoose, ListLooseWithItems, ListItemLoose}.

-doc """
Build the list-looseness cache when nesting is deep enough to pay for it.
""".
-spec maybe_cache_list_looseness(Events, OptionLooseness, ListDepth) -> OptionLooseness when
    Events :: markdown_vec:t(markdown_event:t()),
    OptionLooseness :: markdown_option:t(list_looseness()),
    ListDepth :: non_neg_integer().
maybe_cache_list_looseness(Events = #markdown_vec{}, none, ListDepth) when
    ListDepth >= ?LIST_LOOSENESS_CACHE_MIN_DEPTH
->
    {some, list_looseness(Events)};
maybe_cache_list_looseness(_Events = #markdown_vec{}, OptionLooseness, _ListDepth) ->
    OptionLooseness.

-doc """
Read cached list looseness when present, otherwise scan.
""".
-spec list_loose_with_cache(Events, OptionLooseness, Index, IncludeItems) -> boolean() when
    Events :: markdown_vec:t(markdown_event:t()),
    OptionLooseness :: markdown_option:t(list_looseness()),
    Index :: markdown_vec:index(),
    IncludeItems :: boolean().
list_loose_with_cache(_Events = #markdown_vec{}, {some, Looseness}, Index, IncludeItems) ->
    cached_list_loose(Looseness, Index, IncludeItems);
list_loose_with_cache(Events = #markdown_vec{}, none, Index, IncludeItems) ->
    list_loose(Events, Index, IncludeItems).

-doc """
Read cached list-item looseness when present, otherwise scan.
""".
-spec list_item_loose_with_cache(Events, OptionLooseness, Index) -> boolean() when
    Events :: markdown_vec:t(markdown_event:t()),
    OptionLooseness :: markdown_option:t(list_looseness()),
    Index :: markdown_vec:index().
list_item_loose_with_cache(_Events = #markdown_vec{}, {some, Looseness}, Index) ->
    cached_list_item_loose(Looseness, Index);
list_item_loose_with_cache(Events = #markdown_vec{}, none, Index) ->
    list_item_loose(Events, Index).

-doc """
Read cached list looseness.
""".
-spec cached_list_loose(Looseness, Index, IncludeItems) -> boolean() when
    Looseness :: list_looseness(), Index :: markdown_vec:index(), IncludeItems :: boolean().
cached_list_loose({list_looseness, ListLoose, _ListLooseWithItems, _ListItemLoose}, Index, false) ->
    maps:get(Index, ListLoose, false);
cached_list_loose({list_looseness, _ListLoose, ListLooseWithItems, _ListItemLoose}, Index, true) ->
    maps:get(Index, ListLooseWithItems, false).

-doc """
Read cached list-item looseness.
""".
-spec cached_list_item_loose(Looseness, Index) -> boolean() when
    Looseness :: list_looseness(), Index :: markdown_vec:index().
cached_list_item_loose({list_looseness, _ListLoose, _ListLooseWithItems, ListItemLoose}, Index) ->
    maps:get(Index, ListItemLoose, false).

-doc """
Figure out if a list is spread or not.

When `IncludeItems = true` is passed, infers whether the list as a whole
is "loose".
""".
-spec list_loose(Events, Index, IncludeItems) -> boolean() when
    Events :: markdown_vec:t(markdown_event:t()), Index :: markdown_vec:index(), IncludeItems :: boolean().
list_loose(Events = #markdown_vec{}, Index, IncludeItems) when
    Index >= 0 andalso Index < ?markdown_vec_size(Events) andalso is_boolean(IncludeItems)
->
    %% BEGIN: assertions
    #markdown_event{name = Name} = markdown_vec:get(Events, Index),
    ?assert((Name =:= list_ordered) orelse (Name =:= list_unordered), "expected list"),
    %% END: assertions
    list_loose_loop(Events, Index, 0, Name, IncludeItems).

-doc """
Figure out if an item is spread or not.
""".
%% @doc Figure out if an item is spread or not.
-spec list_item_loose(Events, Index) -> boolean() when
    Events :: markdown_vec:t(Event), Event :: markdown_event:t(), Index :: markdown_vec:index().
list_item_loose(Events = #markdown_vec{}, Index) when Index >= 0 andalso Index < ?markdown_vec_size(Events) ->
    %% BEGIN: assertions
    ?assertMatch(#markdown_event{name = 'list_item'}, markdown_vec:get(Events, Index), "expected list item"),
    %% END: assertions
    list_item_loose_loop(Events, Index, 0).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec check_at_prefix(Events, Before) -> boolean() when
    Events :: markdown_vec:t(Event), Event :: markdown_event:t(), Before :: markdown_vec:index().
check_at_prefix(Events, Before) ->
    BeforeEvent = markdown_vec:get(Events, Before),

    case BeforeEvent#markdown_event.name of
        space_or_tab ->
            check_at_prefix(Events, Before - 2);
        list_item_prefix ->
            true;
        _ ->
            false
    end.

-spec check_empty_item_or_quote(Events, Before) -> empty_list_item | empty_block_quote | none when
    Events :: markdown_vec:t(markdown_event:t()), Before :: markdown_vec:index().
check_empty_item_or_quote(Events, Before) ->
    BeforeEvent = markdown_vec:get(Events, Before),

    case BeforeEvent#markdown_event.name of
        list_item ->
            Before2 = Before - 1,
            Before2Event = markdown_vec:get(Events, Before2),

            case Before2Event#markdown_event.name of
                space_or_tab ->
                    check_empty_item_or_quote_after_space(Events, Before2 - 2);
                _ ->
                    check_empty_item_or_quote_direct(Events, Before2)
            end;
        _ ->
            none
    end.

-spec check_empty_item_or_quote_after_space(Events, Before) -> empty_list_item | empty_block_quote | none when
    Events :: markdown_vec:t(markdown_event:t()), Before :: markdown_vec:index().
check_empty_item_or_quote_after_space(Events, Before) ->
    BeforeEvent = markdown_vec:get(Events, Before),

    case BeforeEvent#markdown_event.name of
        block_quote ->
            Before2 = Before - 1,
            Before2Event = markdown_vec:get(Events, Before2),

            case Before2Event#markdown_event.name of
                block_quote_prefix ->
                    empty_block_quote;
                _ ->
                    none
            end;
        list_item_prefix ->
            empty_list_item;
        _ ->
            none
    end.

-spec check_empty_item_or_quote_direct(Events, Before) -> empty_list_item | empty_block_quote | none when
    Events :: markdown_vec:t(markdown_event:t()), Before :: markdown_vec:index().
check_empty_item_or_quote_direct(Events, Before) ->
    BeforeEvent = markdown_vec:get(Events, Before),

    case BeforeEvent#markdown_event.name of
        block_quote ->
            Before2 = Before - 1,
            Before2Event = markdown_vec:get(Events, Before2),

            case Before2Event#markdown_event.name of
                block_quote_prefix ->
                    empty_block_quote;
                _ ->
                    none
            end;
        list_item_prefix ->
            empty_list_item;
        _ ->
            none
    end.

-spec gfm_table_align_loop(Events, Index, Align) -> Align when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Index :: markdown_vec:index(),
    Align :: markdown_vec:t(AlignKind),
    AlignKind :: markdown_align_kind:t().
gfm_table_align_loop(Events, Index, Align1) when
    Index >= 0 andalso Index < ?markdown_vec_size(Events)
->
    Event = markdown_vec:get(Events, Index),
    case Event of
        #markdown_event{kind = enter, name = gfm_table_delimiter_cell_value} ->
            %% Start of alignment value: set a new column.
            NextEvent = markdown_vec:get(Events, Index + 1),
            AlignKind =
                case NextEvent of
                    #markdown_event{name = gfm_table_delimiter_marker} ->
                        markdown_align_kind:left();
                    _ ->
                        markdown_align_kind:none()
                end,
            Align2 = markdown_vec:push(Align1, AlignKind),
            gfm_table_align_loop(Events, Index + 1, Align2);
        #markdown_event{kind = exit, name = gfm_table_delimiter_cell_value} ->
            PrevEvent = markdown_vec:get(Events, Index - 1),
            case PrevEvent of
                #markdown_event{name = gfm_table_delimiter_marker} ->
                    %% End of alignment value: change the column.
                    AlignKind =
                        case markdown_vec:last(Align1) of
                            left ->
                                markdown_align_kind:center();
                            _ ->
                                markdown_align_kind:right()
                        end,
                    Align2 = markdown_vec:set_last(Align1, AlignKind),
                    gfm_table_align_loop(Events, Index + 1, Align2);
                _ ->
                    gfm_table_align_loop(Events, Index + 1, Align1)
            end;
        #markdown_event{kind = exit, name = gfm_table_delimiter_row} ->
            Align1;
        _ ->
            gfm_table_align_loop(Events, Index + 1, Align1)
    end.

-spec list_looseness_loop(Events, Index, Stack, ListLoose, ListLooseWithItems, ListItemLoose) ->
    {ListLoose, ListLooseWithItems, ListItemLoose}
when
    Events :: markdown_vec:t(markdown_event:t()),
    Index :: markdown_vec:index(),
    Stack :: [list_looseness_frame()],
    ListLoose :: #{markdown_vec:index() => boolean()},
    ListLooseWithItems :: #{markdown_vec:index() => boolean()},
    ListItemLoose :: #{markdown_vec:index() => boolean()}.
list_looseness_loop(Events = #markdown_vec{}, Index, Stack, ListLoose1, ListLooseWithItems1, ListItemLoose1) when
    Index >= 0 andalso Index < ?markdown_vec_size(Events)
->
    Event = markdown_vec:get(Events, Index),
    case Event#markdown_event.kind of
        enter ->
            Stack2 = list_looseness_push(Index, Event#markdown_event.name, Stack),
            list_looseness_loop(Events, Index + 1, Stack2, ListLoose1, ListLooseWithItems1, ListItemLoose1);
        exit ->
            {Stack2, ListLoose2, ListLooseWithItems2, ListItemLoose2} = list_looseness_pop(
                Events, Index, Event#markdown_event.name, Stack, ListLoose1, ListLooseWithItems1, ListItemLoose1
            ),
            list_looseness_loop(Events, Index + 1, Stack2, ListLoose2, ListLooseWithItems2, ListItemLoose2)
    end;
list_looseness_loop(_Events = #markdown_vec{}, _Index, _Stack, ListLoose, ListLooseWithItems, ListItemLoose) ->
    {ListLoose, ListLooseWithItems, ListItemLoose}.

-spec list_looseness_push(Index, Name, Stack) -> Stack when
    Index :: markdown_vec:index(), Name :: markdown_event:name(), Stack :: [list_looseness_frame()].
list_looseness_push(Index, Name, Stack) when Name =:= list_ordered orelse Name =:= list_unordered ->
    [{list, Index, Name, false, false} | Stack];
list_looseness_push(Index, list_item, Stack) ->
    [{list_item, Index, false} | Stack];
list_looseness_push(_Index, Name, Stack) ->
    [{other, Name} | Stack].

-spec list_looseness_pop(Events, Index, Name, Stack, ListLoose, ListLooseWithItems, ListItemLoose) ->
    {Stack, ListLoose, ListLooseWithItems, ListItemLoose}
when
    Events :: markdown_vec:t(markdown_event:t()),
    Index :: markdown_vec:index(),
    Name :: markdown_event:name(),
    Stack :: [list_looseness_frame()],
    ListLoose :: #{markdown_vec:index() => boolean()},
    ListLooseWithItems :: #{markdown_vec:index() => boolean()},
    ListItemLoose :: #{markdown_vec:index() => boolean()}.
list_looseness_pop(
    Events, Index, blank_line_ending, [_BlankLine | Stack], ListLoose, ListLooseWithItems, ListItemLoose
) ->
    Stack2 = list_looseness_mark_blank_line(Events, Index, Stack),
    {Stack2, ListLoose, ListLooseWithItems, ListItemLoose};
list_looseness_pop(
    _Events, _Index, list_item, [{list_item, Start, Loose} | Stack1], ListLoose, ListLooseWithItems, ListItemLoose1
) ->
    ListItemLoose2 = maps:put(Start, Loose, ListItemLoose1),
    Stack2 =
        case Loose of
            true ->
                list_looseness_mark_direct_item(Stack1);
            false ->
                Stack1
        end,
    {Stack2, ListLoose, ListLooseWithItems, ListItemLoose2};
list_looseness_pop(
    _Events,
    _Index,
    Name,
    [{list, Start, Name, Loose, ItemLoose} | Stack],
    ListLoose1,
    ListLooseWithItems1,
    ListItemLoose
) when
    Name =:= list_ordered orelse Name =:= list_unordered
->
    ListLoose2 = maps:put(Start, Loose, ListLoose1),
    ListLooseWithItems2 = maps:put(Start, Loose orelse ItemLoose, ListLooseWithItems1),
    {Stack, ListLoose2, ListLooseWithItems2, ListItemLoose};
list_looseness_pop(_Events, _Index, _Name, [_Other | Stack], ListLoose, ListLooseWithItems, ListItemLoose) ->
    {Stack, ListLoose, ListLooseWithItems, ListItemLoose}.

-spec list_looseness_mark_blank_line(Events, Index, Stack) -> Stack when
    Events :: markdown_vec:t(markdown_event:t()), Index :: markdown_vec:index(), Stack :: [list_looseness_frame()].
list_looseness_mark_blank_line(Events, Index, [{list_item, Start, Loose} | Stack]) ->
    case check_at_prefix(Events, Index - 2) of
        true ->
            [{list_item, Start, Loose} | Stack];
        false ->
            [{list_item, Start, true} | Stack]
    end;
list_looseness_mark_blank_line(Events, Index, [{list, Start, Name, Loose, ItemLoose} | Stack]) ->
    case check_empty_item_or_quote(Events, Index - 2) of
        empty_list_item ->
            [{list, Start, Name, Loose, ItemLoose} | Stack];
        empty_block_quote ->
            [{list, Start, Name, Loose, ItemLoose} | Stack];
        none ->
            [{list, Start, Name, true, ItemLoose} | Stack]
    end;
list_looseness_mark_blank_line(_Events, _Index, Stack) ->
    Stack.

-spec list_looseness_mark_direct_item(Stack) -> Stack when Stack :: [list_looseness_frame()].
list_looseness_mark_direct_item([{list, Start, Name, Loose, _ItemLoose} | Stack]) ->
    [{list, Start, Name, Loose, true} | Stack];
list_looseness_mark_direct_item(Stack) ->
    Stack.

-spec list_item_loose_loop(Events, Index, Balance) -> boolean() when
    Events :: markdown_vec:t(Event), Event :: markdown_event:t(), Index :: markdown_vec:index(), Balance :: integer().
list_item_loose_loop(Events, Index, Balance) ->
    case Index < ?markdown_vec_size(Events) of
        false ->
            false;
        true ->
            Event = markdown_vec:get(Events, Index),

            NewBalance =
                case Event#markdown_event.kind of
                    enter ->
                        Balance + 1;
                    exit ->
                        Balance - 1
                end,

            case {NewBalance, Event#markdown_event.name} of
                {1, blank_line_ending} ->
                    %% Blank line directly after a prefix:
                    %%
                    %% ```markdown
                    %% > | -␊
                    %%      ^
                    %%   |   a
                    %% ```
                    AtPrefix = check_at_prefix(Events, Index - 2),

                    case AtPrefix of
                        true ->
                            list_item_loose_loop(Events, Index + 1, NewBalance);
                        false ->
                            true
                    end;
                {0, list_item} ->
                    %% Done.
                    false;
                _ ->
                    list_item_loose_loop(Events, Index + 1, NewBalance)
            end
    end.

-spec list_loose_loop(Events, Index, Balance, Name, IncludeItems) -> boolean() when
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    Index :: markdown_vec:index(),
    Balance :: integer(),
    Name :: atom(),
    IncludeItems :: boolean().
list_loose_loop(Events, Index, Balance, Name, IncludeItems) ->
    case Index < ?markdown_vec_size(Events) of
        false ->
            false;
        true ->
            Event = markdown_vec:get(Events, Index),

            case Event#markdown_event.kind of
                enter ->
                    NewBalance = Balance + 1,

                    case IncludeItems andalso NewBalance =:= 2 andalso Event#markdown_event.name =:= list_item of
                        true ->
                            case list_item_loose(Events, Index) of
                                true ->
                                    true;
                                false ->
                                    list_loose_loop(Events, Index + 1, NewBalance, Name, IncludeItems)
                            end;
                        false ->
                            list_loose_loop(Events, Index + 1, NewBalance, Name, IncludeItems)
                    end;
                exit ->
                    NewBalance = Balance - 1,

                    case {NewBalance, Event#markdown_event.name} of
                        {1, blank_line_ending} ->
                            %% Blank line directly after item, which is just a prefix.
                            %%
                            %% ```markdown
                            %% > | -␊
                            %%      ^
                            %%   | - a
                            %% ```

                            %% Blank line at block quote prefix:
                            %%
                            %% ```markdown
                            %% > | * >␊
                            %%        ^
                            %%   | * a
                            %% ```

                            Result = check_empty_item_or_quote(Events, Index - 2),

                            case Result of
                                empty_list_item ->
                                    list_loose_loop(Events, Index + 1, NewBalance, Name, IncludeItems);
                                empty_block_quote ->
                                    list_loose_loop(Events, Index + 1, NewBalance, Name, IncludeItems);
                                none ->
                                    true
                            end;
                        {0, EventName} when EventName =:= Name ->
                            %% Done.
                            false;
                        _ ->
                            list_loose_loop(Events, Index + 1, NewBalance, Name, IncludeItems)
                    end
            end
    end.
