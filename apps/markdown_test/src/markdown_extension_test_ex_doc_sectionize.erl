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
-module(markdown_extension_test_ex_doc_sectionize).
-moduledoc false.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").
-behaviour(markdown_extension).

%% API
-export([
    constructs/1,
    html_hooks/1,
    id/0,
    init/1
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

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
        markdown_extension_html:document(fun html_document/1)
    ].

-spec id() -> Id when Id :: module().
id() ->
    ?MODULE.

-spec init(Options) -> Result when Options :: map(), Result :: markdown_extension:init_result().
init(Options) ->
    {ok, Options}.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec html_document(Context) -> Result when
    Context :: markdown_extension_html:document_context(),
    Result :: markdown_extension_html:document_result().
html_document(Context1) ->
    Html = markdown_extension_html:document_html(Context1),
    markdown_extension_html:replace_document(Context1, sectionize(Html)).

%% @private
-spec sectionize(Html) -> Html when Html :: binary().
sectionize(Html) ->
    sectionize_nodes(top_level_nodes(Html)).

%% @private
-spec sectionize_nodes(Nodes) -> Html when Nodes :: [binary()], Html :: binary().
sectionize_nodes(Nodes) ->
    erlang:iolist_to_binary(lists:reverse(sectionize_nodes(Nodes, []))).

%% @private
-spec sectionize_nodes(Nodes, Acc) -> Acc when Nodes :: [binary()], Acc :: [binary()].
sectionize_nodes([], Acc) ->
    Acc;
sectionize_nodes([Node | Rest1], Acc) ->
    case heading_rank(Node) of
        {some, Rank} when Rank =:= 2; Rank =:= 3 ->
            {Inner, Rest2} = take_until_same_rank(Rest1, Rank, []),
            Section = render_section(Rank, Node, sectionize_nodes(Inner)),
            sectionize_nodes(Rest2, [Section | Acc]);
        _ ->
            sectionize_nodes(Rest1, [Node | Acc])
    end.

%% @private
-spec render_section(Rank, Header, InnerHtml) -> Html when
    Rank :: 2..3,
    Header :: binary(),
    InnerHtml :: binary(),
    Html :: binary().
render_section(Rank, Header, InnerHtml) ->
    RankBinary = erlang:integer_to_binary(Rank),
    Class = section_class(RankBinary, attribute_value(<<"class">>, Header)),
    <<"<section class=\"", Class/bytes, "\">", Header/bytes, InnerHtml/bytes, "</section>\n">>.

%% @private
-spec section_class(Rank, OptionClass) -> Class when
    Rank :: binary(),
    OptionClass :: markdown_option:t(binary()),
    Class :: binary().
section_class(Rank, none) ->
    <<"h", Rank/bytes>>;
section_class(Rank, {some, Class}) ->
    <<"h", Rank/bytes, " ", Class/bytes>>.

%% @private
-spec take_until_same_rank(Nodes, Rank, Acc) -> {Inner, Rest} when
    Nodes :: [binary()],
    Rank :: 2..3,
    Acc :: [binary()],
    Inner :: [binary()],
    Rest :: [binary()].
take_until_same_rank([], _Rank, Acc) ->
    {lists:reverse(Acc), []};
take_until_same_rank(Nodes = [Node | Rest], Rank, Acc) ->
    case heading_rank(Node) of
        {some, Rank} ->
            {lists:reverse(Acc), Nodes};
        _ ->
            take_until_same_rank(Rest, Rank, [Node | Acc])
    end.

%% @private
-spec top_level_nodes(Html) -> Nodes when Html :: binary(), Nodes :: [binary()].
top_level_nodes(Html) ->
    top_level_nodes(Html, []).

%% @private
-spec top_level_nodes(Html, Acc) -> Nodes when Html :: binary(), Acc :: [binary()], Nodes :: [binary()].
top_level_nodes(<<>>, Acc) ->
    lists:reverse(Acc);
top_level_nodes(Html, Acc) ->
    {Node, Rest} = take_node(Html),
    top_level_nodes(Rest, [Node | Acc]).

%% @private
-spec take_node(Html) -> {Node, Rest} when Html :: binary(), Node :: binary(), Rest :: binary().
take_node(Html = <<"<", Rest/bytes>>) ->
    case tag_name(Rest) of
        {some, Tag} ->
            take_tagged_node(Html, Tag);
        none ->
            take_text_node(Html)
    end;
take_node(Html) ->
    take_text_node(Html).

%% @private
-spec take_tagged_node(Html, Tag) -> {Node, Rest} when
    Html :: binary(), Tag :: binary(), Node :: binary(), Rest :: binary().
take_tagged_node(Html, Tag) ->
    ClosingTag = <<"</", Tag/bytes, ">">>,
    case binary:match(Html, ClosingTag) of
        {Index, Length} ->
            take_with_line_ending(Html, Index + Length);
        nomatch ->
            take_until_tag_end(Html)
    end.

%% @private
-spec take_until_tag_end(Html) -> {Node, Rest} when Html :: binary(), Node :: binary(), Rest :: binary().
take_until_tag_end(Html) ->
    case binary:match(Html, <<">">>) of
        {Index, Length} ->
            take_with_line_ending(Html, Index + Length);
        nomatch ->
            {Html, <<>>}
    end.

%% @private
-spec take_text_node(Html) -> {Node, Rest} when Html :: binary(), Node :: binary(), Rest :: binary().
take_text_node(Html) ->
    case binary:match(Html, <<"<">>) of
        {0, _Length} ->
            {Html, <<>>};
        {Index, _Length} ->
            erlang:split_binary(Html, Index);
        nomatch ->
            {Html, <<>>}
    end.

%% @private
-spec take_with_line_ending(Html, Index) -> {Node, Rest} when
    Html :: binary(), Index :: non_neg_integer(), Node :: binary(), Rest :: binary().
take_with_line_ending(Html, Index) ->
    {Node, Rest} = erlang:split_binary(Html, Index),
    take_line_ending(Node, Rest).

%% @private
-spec take_line_ending(Node, Rest) -> {Node, Rest} when Node :: binary(), Rest :: binary().
take_line_ending(Node, <<"\r\n", Rest/bytes>>) ->
    {<<Node/bytes, "\r\n">>, Rest};
take_line_ending(Node, <<"\n", Rest/bytes>>) ->
    {<<Node/bytes, "\n">>, Rest};
take_line_ending(Node, Rest) ->
    {Node, Rest}.

%% @private
-spec tag_name(Html) -> OptionTag when Html :: binary(), OptionTag :: markdown_option:t(binary()).
tag_name(Html) ->
    tag_name(Html, <<>>).

%% @private
-spec tag_name(Html, Acc) -> OptionTag when
    Html :: binary(), Acc :: binary(), OptionTag :: markdown_option:t(binary()).
tag_name(<<Char, Rest/bytes>>, Acc) when Char >= $a, Char =< $z ->
    tag_name(Rest, <<Acc/bytes, Char>>);
tag_name(<<Char, Rest/bytes>>, Acc) when Char >= $0, Char =< $9 ->
    tag_name(Rest, <<Acc/bytes, Char>>);
tag_name(_Html, <<>>) ->
    none;
tag_name(_Html, Acc) ->
    {some, Acc}.

%% @private
-spec heading_rank(Node) -> OptionRank when Node :: binary(), OptionRank :: markdown_option:t(1..6).
heading_rank(<<"<h", Rank, ">", _Rest/bytes>>) when Rank >= $1, Rank =< $6 ->
    {some, Rank - $0};
heading_rank(<<"<h", Rank, " ", _Rest/bytes>>) when Rank >= $1, Rank =< $6 ->
    {some, Rank - $0};
heading_rank(_Node) ->
    none.

%% @private
-spec attribute_value(Key, Html) -> Value when
    Key :: binary(), Html :: binary(), Value :: markdown_option:t(binary()).
attribute_value(Key, Html) ->
    Pattern = <<"\\s", Key/bytes, "=\"([^\"]*)\"">>,
    case re:run(Html, Pattern, [unicode, {capture, [1], binary}]) of
        {match, [Value]} ->
            {some, Value};
        nomatch ->
            none
    end.
