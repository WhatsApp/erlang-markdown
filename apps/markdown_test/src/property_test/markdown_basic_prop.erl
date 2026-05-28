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
-module(markdown_basic_prop).
-moduledoc """
PropEr properties for basic markdown generation.

This module proves that the shared generators in `markdown_generators` produce
valid markdown that parses and renders without crashing, and that basic
structural properties hold.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% Properties
-export([
    prop_document_parses/0,
    prop_paragraph_parses/0,
    prop_heading_parses/0,
    prop_block_quote_parses/0,
    prop_fenced_code_block_parses/0,
    prop_indented_code_block_parses/0,
    prop_unordered_list_parses/0,
    prop_ordered_list_parses/0,
    prop_nested_list_parses/0,
    prop_inline_code_parses/0,
    prop_link_parses/0,
    prop_image_parses/0
]).

%%%=============================================================================
%%% Properties
%%%=============================================================================

-spec prop_document_parses() -> proper:test().
prop_document_parses() ->
    ?FORALL(Doc, markdown_generators:document(), document_parses(Doc)).

-spec prop_paragraph_parses() -> proper:test().
prop_paragraph_parses() ->
    ?FORALL(Para, markdown_generators:paragraph(), paragraph_parses(Para)).

-spec prop_heading_parses() -> proper:test().
prop_heading_parses() ->
    ?FORALL(Heading, markdown_generators:heading(), heading_parses(Heading)).

-spec prop_block_quote_parses() -> proper:test().
prop_block_quote_parses() ->
    ?FORALL(BlockQuote, markdown_generators:block_quote(), block_quote_parses(BlockQuote)).

-spec prop_fenced_code_block_parses() -> proper:test().
prop_fenced_code_block_parses() ->
    ?FORALL(CodeBlock, markdown_generators:fenced_code_block(), code_block_parses(CodeBlock)).

-spec prop_indented_code_block_parses() -> proper:test().
prop_indented_code_block_parses() ->
    ?FORALL(CodeBlock, markdown_generators:indented_code_block(), code_block_parses(CodeBlock)).

-spec prop_unordered_list_parses() -> proper:test().
prop_unordered_list_parses() ->
    ?FORALL(List, markdown_generators:unordered_list(), unordered_list_parses(List)).

-spec prop_ordered_list_parses() -> proper:test().
prop_ordered_list_parses() ->
    ?FORALL(List, markdown_generators:ordered_list(), ordered_list_parses(List)).

-spec prop_nested_list_parses() -> proper:test().
prop_nested_list_parses() ->
    ?FORALL(List, markdown_generators:nested_list(), nested_list_parses(List)).

-spec prop_inline_code_parses() -> proper:test().
prop_inline_code_parses() ->
    ?FORALL(InlineCode, markdown_generators:inline_code(), inline_code_parses(InlineCode)).

-spec prop_link_parses() -> proper:test().
prop_link_parses() ->
    ?FORALL(Link, markdown_generators:link(), link_parses(Link)).

-spec prop_image_parses() -> proper:test().
prop_image_parses() ->
    ?FORALL(Image, markdown_generators:image(), image_parses(Image)).

%% Note: Using proper:test() (not outer_test()) per NOTES.md iter 002

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec document_parses(Doc) -> boolean() when Doc :: binary().
document_parses(Doc) when is_binary(Doc) ->
    {ok, Html} = markdown:to_html(Doc),
    is_binary(Html) andalso byte_size(Html) >= 0;
document_parses(_) ->
    false.

-spec paragraph_parses(Para) -> boolean() when Para :: binary().
paragraph_parses(Para) when is_binary(Para) ->
    {ok, Html} = markdown:to_html(Para),
    % Paragraphs should render to <p>...</p> or similar block content
    is_binary(Html) andalso byte_size(Html) > 0;
paragraph_parses(_) ->
    false.

-spec heading_parses(Heading) -> boolean() when Heading :: binary().
heading_parses(Heading) when is_binary(Heading) ->
    {ok, Html} = markdown:to_html(Heading),
    % Headings should render to <h1>...</h1> through <h6>...</h6>
    is_binary(Html) andalso byte_size(Html) > 0 andalso
        (binary:match(Html, <<"<h">>) =/= nomatch);
heading_parses(_) ->
    false.

-spec block_quote_parses(BlockQuote) -> boolean() when BlockQuote :: binary().
block_quote_parses(BlockQuote) when is_binary(BlockQuote) ->
    {ok, Html} = markdown:to_html(BlockQuote),
    is_binary(Html) andalso byte_size(Html) > 0 andalso
        binary:match(Html, <<"<blockquote">>) =/= nomatch;
block_quote_parses(_) ->
    false.

-spec code_block_parses(CodeBlock) -> boolean() when CodeBlock :: binary().
code_block_parses(CodeBlock) when is_binary(CodeBlock) ->
    {ok, Html} = markdown:to_html(CodeBlock),
    is_binary(Html) andalso byte_size(Html) > 0 andalso
        binary:match(Html, <<"<pre">>) =/= nomatch andalso
        binary:match(Html, <<"<code">>) =/= nomatch;
code_block_parses(_) ->
    false.

-spec unordered_list_parses(List) -> boolean() when List :: binary().
unordered_list_parses(List) when is_binary(List) ->
    {ok, Html} = markdown:to_html(List),
    is_binary(Html) andalso byte_size(Html) > 0 andalso
        binary:match(Html, <<"<ul">>) =/= nomatch andalso
        binary:match(Html, <<"<li>">>) =/= nomatch;
unordered_list_parses(_) ->
    false.

-spec ordered_list_parses(List) -> boolean() when List :: binary().
ordered_list_parses(List) when is_binary(List) ->
    {ok, Html} = markdown:to_html(List),
    is_binary(Html) andalso byte_size(Html) > 0 andalso
        binary:match(Html, <<"<ol">>) =/= nomatch andalso
        binary:match(Html, <<"<li>">>) =/= nomatch;
ordered_list_parses(_) ->
    false.

-spec nested_list_parses(List) -> boolean() when List :: binary().
nested_list_parses(List) when is_binary(List) ->
    {ok, Html} = markdown:to_html(List),
    is_binary(Html) andalso byte_size(Html) > 0 andalso
        list_tag_count(Html) >= 2 andalso
        tag_count(Html, <<"<li">>) >= 2;
nested_list_parses(_) ->
    false.

-spec inline_code_parses(InlineCode) -> boolean() when InlineCode :: binary().
inline_code_parses(InlineCode) when is_binary(InlineCode) ->
    {ok, Html} = markdown:to_html(InlineCode),
    is_binary(Html) andalso byte_size(Html) > 0 andalso
        binary:match(Html, <<"<code">>) =/= nomatch;
inline_code_parses(_) ->
    false.

-spec link_parses(Link) -> boolean() when Link :: binary().
link_parses(Link) when is_binary(Link) ->
    {ok, Html} = markdown:to_html(Link),
    is_binary(Html) andalso byte_size(Html) > 0 andalso
        binary:match(Html, <<"<a">>) =/= nomatch;
link_parses(_) ->
    false.

-spec image_parses(Image) -> boolean() when Image :: binary().
image_parses(Image) when is_binary(Image) ->
    {ok, Html} = markdown:to_html(Image),
    is_binary(Html) andalso byte_size(Html) > 0 andalso
        binary:match(Html, <<"<img">>) =/= nomatch;
image_parses(_) ->
    false.

-spec list_tag_count(binary()) -> non_neg_integer().
list_tag_count(Html) ->
    tag_count(Html, <<"<ul">>) + tag_count(Html, <<"<ol">>).

-spec tag_count(binary(), binary()) -> non_neg_integer().
tag_count(Html, Tag) ->
    length(binary:matches(Html, Tag)).
