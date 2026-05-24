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
-module(markdown_extension_test_ex_doc_admonition).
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
    markdown_extension_html:replace_document(Context1, admonitionize(Html)).

%% @private
-spec admonitionize(Html) -> Html when Html :: binary().
admonitionize(Html) ->
    admonitionize_nodes(top_level_nodes(Html)).

%% @private
-spec admonitionize_nodes(Nodes) -> Html when Nodes :: [binary()], Html :: binary().
admonitionize_nodes(Nodes) ->
    erlang:iolist_to_binary([admonitionize_node(Node) || Node <- Nodes]).

%% @private
-spec admonitionize_node(Node) -> Html when Node :: binary(), Html :: binary().
admonitionize_node(Node) ->
    case blockquote_parts(Node) of
        {some, BlockquoteAttributes, InnerHtml, Tail} ->
            admonitionize_blockquote(Node, BlockquoteAttributes, InnerHtml, Tail);
        none ->
            Node
    end.

%% @private
-spec admonitionize_blockquote(Node, BlockquoteAttributes, InnerHtml, Tail) -> Html when
    Node :: binary(),
    BlockquoteAttributes :: binary(),
    InnerHtml :: binary(),
    Tail :: binary(),
    Html :: binary().
admonitionize_blockquote(Node, BlockquoteAttributes, InnerHtml, Tail) ->
    case top_level_nodes(InnerHtml) of
        [Heading | Rest] ->
            case heading_admonition(Heading) of
                {some, AdmonitionClass, HeadingHtml} ->
                    render_section(BlockquoteAttributes, AdmonitionClass, HeadingHtml, Rest, Tail);
                none ->
                    Node
            end;
        [] ->
            Node
    end.

%% @private
-spec render_section(BlockquoteAttributes, AdmonitionClass, HeadingHtml, Rest, Tail) -> Html when
    BlockquoteAttributes :: binary(),
    AdmonitionClass :: binary(),
    HeadingHtml :: binary(),
    Rest :: [binary()],
    Tail :: binary(),
    Html :: binary().
render_section(BlockquoteAttributes, AdmonitionClass, HeadingHtml, Rest, Tail) ->
    SectionAttributes = section_attributes(BlockquoteAttributes, AdmonitionClass),
    RestHtml = erlang:iolist_to_binary(Rest),
    <<"<section", SectionAttributes/bytes, ">", HeadingHtml/bytes, RestHtml/bytes, "</section>", Tail/bytes>>.

%% @private
-spec section_attributes(BlockquoteAttributes, AdmonitionClass) -> Attributes when
    BlockquoteAttributes :: binary(),
    AdmonitionClass :: binary(),
    Attributes :: binary().
section_attributes(BlockquoteAttributes, AdmonitionClass) ->
    Class = section_class(AdmonitionClass, attribute_value(<<"class">>, BlockquoteAttributes)),
    ExtraAttributes = remove_attribute(<<"class">>, BlockquoteAttributes),
    <<" role=\"note\" class=\"", Class/bytes, "\"", ExtraAttributes/bytes>>.

%% @private
-spec section_class(AdmonitionClass, BlockquoteClass) -> Class when
    AdmonitionClass :: binary(),
    BlockquoteClass :: markdown_option:t(binary()),
    Class :: binary().
section_class(AdmonitionClass, none) ->
    AdmonitionClass;
section_class(AdmonitionClass, {some, BlockquoteClass}) ->
    join_classes([AdmonitionClass | class_tokens(BlockquoteClass)]).

%% @private
-spec heading_admonition(Heading) -> Result when
    Heading :: binary(),
    Result :: none | {some, AdmonitionClass :: binary(), HeadingHtml :: binary()}.
heading_admonition(Heading) ->
    case heading_parts(Heading) of
        {some, Rank, Attributes, Content, Tail} ->
            heading_admonition(Rank, Attributes, Content, Tail);
        none ->
            none
    end.

%% @private
-spec heading_admonition(Rank, Attributes, Content, Tail) -> Result when
    Rank :: binary(),
    Attributes :: binary(),
    Content :: binary(),
    Tail :: binary(),
    Result :: none | {some, AdmonitionClass :: binary(), HeadingHtml :: binary()}.
heading_admonition(Rank, Attributes, Content, Tail) ->
    case attribute_value(<<"class">>, Attributes) of
        {some, Class} ->
            case admonition_class(Class) of
                {some, AdmonitionClass} ->
                    HeadingAttributes = heading_attributes(Attributes, Class),
                    HeadingHtml = render_heading(Rank, HeadingAttributes, Content, Tail),
                    {some, AdmonitionClass, HeadingHtml};
                none ->
                    none
            end;
        none ->
            none
    end.

%% @private
-spec heading_attributes(Attributes, Class) -> HeadingAttributes when
    Attributes :: binary(), Class :: binary(), HeadingAttributes :: binary().
heading_attributes(Attributes, Class) ->
    ExtraAttributes = remove_attribute(<<"class">>, Attributes),
    <<" class=\"admonition-title ", Class/bytes, "\"", ExtraAttributes/bytes>>.

%% @private
-spec render_heading(Rank, Attributes, Content, Tail) -> Html when
    Rank :: binary(),
    Attributes :: binary(),
    Content :: binary(),
    Tail :: binary(),
    Html :: binary().
render_heading(Rank, Attributes, Content, Tail) ->
    <<"<h", Rank/bytes, Attributes/bytes, ">", Content/bytes, "</h", Rank/bytes, ">", Tail/bytes>>.

%% @private
-spec admonition_class(Class) -> Result when Class :: binary(), Result :: none | {some, binary()}.
admonition_class(Class) ->
    AdmonitionClasses = [Token || Token <- class_tokens(Class), is_admonition_class(Token)],
    case AdmonitionClasses of
        [] ->
            none;
        _ ->
            {some, join_classes([<<"admonition">> | AdmonitionClasses])}
    end.

%% @private
-spec is_admonition_class(Class) -> boolean() when Class :: binary().
is_admonition_class(<<"warning">>) ->
    true;
is_admonition_class(<<"error">>) ->
    true;
is_admonition_class(<<"info">>) ->
    true;
is_admonition_class(<<"tip">>) ->
    true;
is_admonition_class(<<"neutral">>) ->
    true;
is_admonition_class(_Class) ->
    false.

%% @private
-spec class_tokens(Class) -> Tokens when Class :: binary(), Tokens :: [binary()].
class_tokens(Class) ->
    [Token || Token <- binary:split(Class, <<" ">>, [global]), Token =/= <<>>].

%% @private
-spec join_classes(Classes) -> Class when Classes :: [binary()], Class :: binary().
join_classes(Classes) ->
    erlang:iolist_to_binary(lists:join(<<" ">>, Classes)).

%% @private
-spec blockquote_parts(Node) -> Result when
    Node :: binary(),
    Result :: none | {some, Attributes :: binary(), InnerHtml :: binary(), Tail :: binary()}.
blockquote_parts(<<"<blockquote", Rest1/bytes>>) ->
    case binary:match(Rest1, <<">">>) of
        {OpenEndIndex, OpenEndLength} ->
            {Attributes, Rest2} = erlang:split_binary(Rest1, OpenEndIndex),
            <<_:OpenEndLength/bytes, Rest3/bytes>> = Rest2,
            blockquote_inner(Attributes, strip_leading_line_ending(Rest3));
        nomatch ->
            none
    end;
blockquote_parts(_Node) ->
    none.

%% @private
-spec blockquote_inner(Attributes, Html) -> Result when
    Attributes :: binary(),
    Html :: binary(),
    Result :: none | {some, Attributes :: binary(), InnerHtml :: binary(), Tail :: binary()}.
blockquote_inner(Attributes, Html) ->
    case binary:match(Html, <<"</blockquote>">>) of
        {CloseIndex, CloseLength} ->
            {InnerHtml, Rest1} = erlang:split_binary(Html, CloseIndex),
            <<_:CloseLength/bytes, Tail/bytes>> = Rest1,
            {some, Attributes, InnerHtml, Tail};
        nomatch ->
            none
    end.

%% @private
-spec heading_parts(Node) -> Result when
    Node :: binary(),
    Result ::
        none
        | {some, Rank :: binary(), Attributes :: binary(), Content :: binary(), Tail :: binary()}.
heading_parts(<<"<h", Rank, Rest1/bytes>>) when Rank =:= $3; Rank =:= $4 ->
    case binary:match(Rest1, <<">">>) of
        {OpenEndIndex, OpenEndLength} ->
            {Attributes, Rest2} = erlang:split_binary(Rest1, OpenEndIndex),
            <<_:OpenEndLength/bytes, Rest3/bytes>> = Rest2,
            heading_content(<<Rank>>, Attributes, Rest3);
        nomatch ->
            none
    end;
heading_parts(_Node) ->
    none.

%% @private
-spec heading_content(Rank, Attributes, Html) -> Result when
    Rank :: binary(),
    Attributes :: binary(),
    Html :: binary(),
    Result ::
        none
        | {some, Rank :: binary(), Attributes :: binary(), Content :: binary(), Tail :: binary()}.
heading_content(Rank, Attributes, Html) ->
    ClosingTag = <<"</h", Rank/bytes, ">">>,
    case binary:match(Html, ClosingTag) of
        {CloseIndex, CloseLength} ->
            {Content, Rest1} = erlang:split_binary(Html, CloseIndex),
            <<_:CloseLength/bytes, Tail/bytes>> = Rest1,
            {some, Rank, Attributes, Content, Tail};
        nomatch ->
            none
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
-spec strip_leading_line_ending(Html) -> Html when Html :: binary().
strip_leading_line_ending(<<"\r\n", Rest/bytes>>) ->
    Rest;
strip_leading_line_ending(<<"\n", Rest/bytes>>) ->
    Rest;
strip_leading_line_ending(Html) ->
    Html.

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
-spec attribute_value(Key, Attributes) -> Value when
    Key :: binary(), Attributes :: binary(), Value :: markdown_option:t(binary()).
attribute_value(Key, Attributes) ->
    Pattern = <<"\\s", Key/bytes, "=\"([^\"]*)\"">>,
    case re:run(Attributes, Pattern, [unicode, {capture, [1], binary}]) of
        {match, [Value]} ->
            {some, Value};
        nomatch ->
            none
    end.

%% @private
-spec remove_attribute(Key, Attributes) -> Attributes when Key :: binary(), Attributes :: binary().
remove_attribute(Key, Attributes) ->
    Pattern = <<"\\s", Key/bytes, "=\"[^\"]*\"">>,
    re:replace(Attributes, Pattern, <<>>, [global, unicode, {return, binary}]).
