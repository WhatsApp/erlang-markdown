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
-module(markdown_extension_test_ex_doc_livebook).
-moduledoc """
ExDoc/Livebook compatibility fixture used by the test suite.

Livebook marks output cells with the exact HTML comment
`<!-- livebook:{"output":true} -->`. The marker is consumed from the rendered
document and, when the next rendered node is an adjacent `<pre><code>` block,
the block's `<code>` tag receives an `output` class. Existing `class`
attributes are preserved by appending `output`.

The scan is intentionally narrow. This module is not a general HTML parser and
does not add parser-level syntax. It only recognizes the exact marker emitted
by Livebook and the simple HTML shapes produced by the markdown compiler for
code blocks in these ExDoc compatibility tests.
""".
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

%% Macros
-define(livebook_output_marker, <<"<!-- livebook:{\"output\":true} -->">>).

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

-spec html_document(Context) -> Result when
    Context :: markdown_extension_html:document_context(),
    Result :: markdown_extension_html:document_result().
html_document(Context1) ->
    Html = markdown_extension_html:document_html(Context1),
    markdown_extension_html:replace_document(Context1, rewrite_livebook_outputs(Html)).

%% Consume exact Livebook output markers and rewrite only the immediately
%% following rendered code block. A marker followed by any other rendered node is
%% discarded without affecting later code blocks; that keeps adjacency
%% load-bearing and matches ExDoc's treatment of output cells.
-spec rewrite_livebook_outputs(Html) -> Html when Html :: binary().
rewrite_livebook_outputs(Html) ->
    rewrite_livebook_outputs(Html, []).

-spec rewrite_livebook_outputs(Html, Acc) -> Output when
    Html :: binary(), Acc :: [binary()], Output :: binary().
rewrite_livebook_outputs(<<>>, Acc) ->
    erlang:iolist_to_binary(lists:reverse(Acc));
rewrite_livebook_outputs(Html, Acc) ->
    case take_livebook_marker(Html) of
        {some, Rest1} ->
            case take_pre_code_block(Rest1) of
                {some, CodeBlock, Rest2} ->
                    rewrite_livebook_outputs(Rest2, [add_output_class(CodeBlock) | Acc]);
                none ->
                    rewrite_livebook_outputs(Rest1, Acc)
            end;
        none ->
            {Node, Rest} = take_node(Html),
            rewrite_livebook_outputs(Rest, [Node | Acc])
    end.

-spec take_livebook_marker(Html) -> Result when
    Html :: binary(), Result :: none | {some, Rest :: binary()}.
take_livebook_marker(Html) ->
    case binary:match(Html, ?livebook_output_marker) of
        {0, Length} ->
            <<_:Length/bytes, Rest/bytes>> = Html,
            {some, strip_leading_line_ending(Rest)};
        _ ->
            none
    end.

%% A rewritten output block must be the next rendered node after the consumed
%% marker. The compiler may leave one line ending after an HTML comment, so
%% take_livebook_marker/1 strips only that single separator before this check.
-spec take_pre_code_block(Html) -> Result when
    Html :: binary(), Result :: none | {some, CodeBlock :: binary(), Rest :: binary()}.
take_pre_code_block(Html = <<"<pre", _Rest/bytes>>) ->
    case binary:match(Html, <<"</pre>">>) of
        {CloseIndex, CloseLength} ->
            {Node, Rest} = split_with_line_ending(Html, CloseIndex + CloseLength),
            {some, Node, Rest};
        nomatch ->
            none
    end;
take_pre_code_block(_Html) ->
    none.

%% Split the rendered document into just enough nodes to preserve marker/code
%% adjacency. This deliberately scans for tags and compiler-produced `<pre>`
%% blocks instead of accepting arbitrary HTML.
-spec take_node(Html) -> {Node, Rest} when Html :: binary(), Node :: binary(), Rest :: binary().
take_node(Html = <<"<pre", _Rest/bytes>>) ->
    case take_pre_code_block(Html) of
        {some, Node, Rest} ->
            {Node, Rest};
        none ->
            {Html, <<>>}
    end;
take_node(Html = <<"<", Rest/bytes>>) ->
    case tag_name(Rest) of
        {some, Tag} ->
            take_tagged_node(Html, Tag);
        none ->
            take_until_tag_end(Html)
    end;
take_node(Html) ->
    case first_special_index(Html) of
        {some, 0} ->
            take_until_tag_end(Html);
        {some, Index} ->
            erlang:split_binary(Html, Index);
        none ->
            {Html, <<>>}
    end.

-spec first_special_index(Html) -> Index when
    Html :: binary(), Index :: markdown_option:t(non_neg_integer()).
first_special_index(Html) ->
    first_index([binary:match(Html, ?livebook_output_marker), binary:match(Html, <<"<pre">>)]).

-spec first_index(Matches) -> Index when
    Matches :: [nomatch | {non_neg_integer(), non_neg_integer()}],
    Index :: markdown_option:t(non_neg_integer()).
first_index(Matches) ->
    Indices = [Index || {Index, _Length} <- Matches],
    case Indices of
        [] ->
            none;
        _ ->
            {some, lists:min(Indices)}
    end.

-spec take_tagged_node(Html, Tag) -> {Node, Rest} when
    Html :: binary(), Tag :: binary(), Node :: binary(), Rest :: binary().
take_tagged_node(Html, Tag) ->
    ClosingTag = <<"</", Tag/bytes, ">">>,
    case binary:match(Html, ClosingTag) of
        {Index, Length} ->
            split_with_line_ending(Html, Index + Length);
        nomatch ->
            take_until_tag_end(Html)
    end.

-spec take_until_tag_end(Html) -> {Node, Rest} when Html :: binary(), Node :: binary(), Rest :: binary().
take_until_tag_end(Html) ->
    case binary:match(Html, <<">">>) of
        {Index, Length} ->
            split_with_line_ending(Html, Index + Length);
        nomatch ->
            {Html, <<>>}
    end.

-spec split_with_line_ending(Html, Index) -> {Node, Rest} when
    Html :: binary(), Index :: non_neg_integer(), Node :: binary(), Rest :: binary().
split_with_line_ending(Html, Index) ->
    {Node, Rest} = erlang:split_binary(Html, Index),
    take_line_ending(Node, Rest).

-spec take_line_ending(Node, Rest) -> {Node, Rest} when Node :: binary(), Rest :: binary().
take_line_ending(Node, <<"\r\n", Rest/bytes>>) ->
    {<<Node/bytes, "\r\n">>, Rest};
take_line_ending(Node, <<"\n", Rest/bytes>>) ->
    {<<Node/bytes, "\n">>, Rest};
take_line_ending(Node, Rest) ->
    {Node, Rest}.

-spec strip_leading_line_ending(Html) -> Html when Html :: binary().
strip_leading_line_ending(<<"\r\n", Rest/bytes>>) ->
    Rest;
strip_leading_line_ending(<<"\n", Rest/bytes>>) ->
    Rest;
strip_leading_line_ending(Html) ->
    Html.

-spec tag_name(Html) -> OptionTag when Html :: binary(), OptionTag :: markdown_option:t(binary()).
tag_name(Html) ->
    tag_name(Html, <<>>).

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

%% Add the ExDoc output class to the compiler-produced `<code>` opening tag.
%% The helper preserves all non-class attributes and appends to an existing
%% class value instead of replacing language or highlighter classes.
-spec add_output_class(CodeBlock) -> CodeBlock when CodeBlock :: binary().
add_output_class(CodeBlock) ->
    case binary:match(CodeBlock, <<"<code">>) of
        {CodeStart, _Length} ->
            {Prefix, CodeRest} = erlang:split_binary(CodeBlock, CodeStart),
            add_output_class(Prefix, CodeRest);
        nomatch ->
            CodeBlock
    end.

-spec add_output_class(Prefix, CodeRest) -> CodeBlock when
    Prefix :: binary(), CodeRest :: binary(), CodeBlock :: binary().
add_output_class(Prefix, CodeRest) ->
    case binary:match(CodeRest, <<">">>) of
        {OpenEnd, OpenEndLength} ->
            {CodeOpenTag, Rest1} = erlang:split_binary(CodeRest, OpenEnd),
            <<_:OpenEndLength/bytes, Rest2/bytes>> = Rest1,
            CodeOpenTag2 = add_output_class_to_code_tag(CodeOpenTag),
            <<Prefix/bytes, CodeOpenTag2/bytes, ">", Rest2/bytes>>;
        nomatch ->
            <<Prefix/bytes, CodeRest/bytes>>
    end.

-spec add_output_class_to_code_tag(CodeOpenTag) -> CodeOpenTag when CodeOpenTag :: binary().
add_output_class_to_code_tag(<<"<code", Attributes/bytes>>) ->
    case attribute_value(<<"class">>, Attributes) of
        {some, Class} ->
            ExtraAttributes = remove_attribute(<<"class">>, Attributes),
            <<"<code class=\"", Class/bytes, " output\"", ExtraAttributes/bytes>>;
        none ->
            <<"<code class=\"output\"", Attributes/bytes>>
    end.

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

-spec remove_attribute(Key, Attributes) -> Attributes when Key :: binary(), Attributes :: binary().
remove_attribute(Key, Attributes) ->
    Pattern = <<"\\s", Key/bytes, "=\"[^\"]*\"">>,
    re:replace(Attributes, Pattern, <<>>, [global, unicode, {return, binary}]).
