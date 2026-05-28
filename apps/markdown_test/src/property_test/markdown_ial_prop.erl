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
-module(markdown_ial_prop).
-moduledoc """
PropEr properties for generated inline attribute list markdown.

These properties check that generated IAL attaches to the target node in both
rendered HTML and parsed MDAST.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_mdast.hrl").
-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% Properties
-export([
    prop_block_ial_attaches_mdast_attributes/0,
    prop_block_ial_renders_html_attributes/0,
    prop_collapsed_reference_image_ial_attaches_mdast_attributes/0,
    prop_collapsed_reference_image_ial_renders_html_attributes/0,
    prop_full_reference_image_ial_attaches_mdast_attributes/0,
    prop_full_reference_image_ial_renders_html_attributes/0,
    prop_reference_image_ial_attaches_mdast_attributes/0,
    prop_reference_image_ial_renders_html_attributes/0,
    prop_span_ial_attaches_mdast_attributes/0,
    prop_span_ial_renders_html_attributes/0,
    prop_spaced_span_ial_attaches_mdast_attributes/0,
    prop_spaced_span_ial_renders_html_attributes/0
]).

%%%=============================================================================
%%% Properties
%%%=============================================================================

-spec prop_block_ial_renders_html_attributes() -> proper:test().
prop_block_ial_renders_html_attributes() ->
    ?FORALL(Case, markdown_ial_generators:block_ial(), block_ial_renders_html_attributes(Case)).

-spec prop_block_ial_attaches_mdast_attributes() -> proper:test().
prop_block_ial_attaches_mdast_attributes() ->
    ?FORALL(Case, markdown_ial_generators:block_ial(), block_ial_attaches_mdast_attributes(Case)).

-spec prop_span_ial_renders_html_attributes() -> proper:test().
prop_span_ial_renders_html_attributes() ->
    ?FORALL(Case, markdown_ial_generators:span_ial(), span_ial_renders_html_attributes(Case)).

-spec prop_span_ial_attaches_mdast_attributes() -> proper:test().
prop_span_ial_attaches_mdast_attributes() ->
    ?FORALL(Case, markdown_ial_generators:span_ial(), span_ial_attaches_mdast_attributes(Case)).

-spec prop_spaced_span_ial_renders_html_attributes() -> proper:test().
prop_spaced_span_ial_renders_html_attributes() ->
    ?FORALL(
        Case,
        markdown_ial_generators:spaced_span_ial(),
        span_ial_renders_html_attributes(Case)
    ).

-spec prop_spaced_span_ial_attaches_mdast_attributes() -> proper:test().
prop_spaced_span_ial_attaches_mdast_attributes() ->
    ?FORALL(
        Case,
        markdown_ial_generators:spaced_span_ial(),
        span_ial_attaches_mdast_attributes(Case)
    ).

-spec prop_reference_image_ial_renders_html_attributes() -> proper:test().
prop_reference_image_ial_renders_html_attributes() ->
    ?FORALL(
        Case,
        markdown_ial_generators:reference_image_ial(),
        reference_image_ial_renders_html_attributes(Case)
    ).

-spec prop_reference_image_ial_attaches_mdast_attributes() -> proper:test().
prop_reference_image_ial_attaches_mdast_attributes() ->
    ?FORALL(
        Case,
        markdown_ial_generators:reference_image_ial(),
        reference_image_ial_attaches_mdast_attributes(Case)
    ).

-spec prop_full_reference_image_ial_renders_html_attributes() -> proper:test().
prop_full_reference_image_ial_renders_html_attributes() ->
    ?FORALL(
        Case,
        markdown_ial_generators:full_reference_image_ial(),
        reference_image_ial_renders_html_attributes(Case)
    ).

-spec prop_full_reference_image_ial_attaches_mdast_attributes() -> proper:test().
prop_full_reference_image_ial_attaches_mdast_attributes() ->
    ?FORALL(
        Case,
        markdown_ial_generators:full_reference_image_ial(),
        reference_image_ial_attaches_mdast_attributes(Case, full)
    ).

-spec prop_collapsed_reference_image_ial_renders_html_attributes() -> proper:test().
prop_collapsed_reference_image_ial_renders_html_attributes() ->
    ?FORALL(
        Case,
        markdown_ial_generators:collapsed_reference_image_ial(),
        reference_image_ial_renders_html_attributes(Case)
    ).

-spec prop_collapsed_reference_image_ial_attaches_mdast_attributes() -> proper:test().
prop_collapsed_reference_image_ial_attaches_mdast_attributes() ->
    ?FORALL(
        Case,
        markdown_ial_generators:collapsed_reference_image_ial(),
        reference_image_ial_attaches_mdast_attributes(Case, collapsed)
    ).

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec block_ial_renders_html_attributes(markdown_ial_generators:block_ial_case()) -> boolean().
block_ial_renders_html_attributes({Kind, Markdown, ExpectedAttributes}) when is_binary(Markdown) ->
    Options = markdown_options:default(#{extensions => [markdown_ial]}),
    {ok, Html} = markdown:to_html_with_options(Markdown, Options),
    is_binary(Html) andalso
        block_tag_in_html(Kind, Html) andalso
        attributes_in_html(ExpectedAttributes, Html);
block_ial_renders_html_attributes(_) ->
    false.

-spec block_ial_attaches_mdast_attributes(markdown_ial_generators:block_ial_case()) -> boolean().
block_ial_attaches_mdast_attributes({Kind, Markdown, ExpectedAttributes}) when is_binary(Markdown) ->
    Options = markdown_parse_options:default(#{extensions => [markdown_ial]}),
    {ok, Root} = markdown:to_mdast(Markdown, Options),
    case first_root_child(Root) of
        {some, Child} ->
            block_kind_matches(Kind, Child) andalso
                markdown_ial:attributes(Child) =:= ExpectedAttributes;
        none ->
            false
    end;
block_ial_attaches_mdast_attributes(_) ->
    false.

-spec span_ial_renders_html_attributes(markdown_ial_generators:span_ial_case()) -> boolean().
span_ial_renders_html_attributes({Target, Markdown, ExpectedAttributes}) when is_binary(Markdown) ->
    Options = markdown_options:default(#{extensions => [markdown_ial]}),
    {ok, Html} = markdown:to_html_with_options(Markdown, Options),
    is_binary(Html) andalso
        span_target_in_html(Target, Html) andalso
        attributes_in_html(ExpectedAttributes, Html);
span_ial_renders_html_attributes(_) ->
    false.

-spec span_ial_attaches_mdast_attributes(markdown_ial_generators:span_ial_case()) -> boolean().
span_ial_attaches_mdast_attributes({Target, Markdown, ExpectedAttributes}) when is_binary(Markdown) ->
    Options = markdown_parse_options:default(#{extensions => [markdown_ial]}),
    {ok, Root} = markdown:to_mdast(Markdown, Options),
    case first_paragraph_child(Root) of
        {some, Child} ->
            span_target_matches(Target, Child) andalso
                markdown_ial:attributes(Child) =:= ExpectedAttributes;
        none ->
            false
    end;
span_ial_attaches_mdast_attributes(_) ->
    false.

-spec reference_image_ial_renders_html_attributes(markdown_ial_generators:reference_image_ial_case()) ->
    boolean().
reference_image_ial_renders_html_attributes({Markdown, Alt, _Identifier, Url, Title, ExpectedAttributes}) when
    is_binary(Markdown)
->
    Options = markdown_options:default(#{extensions => [markdown_ial]}),
    {ok, Html} = markdown:to_html_with_options(Markdown, Options),
    is_binary(Html) andalso
        image_reference_in_html(Alt, Url, Title, Html) andalso
        attributes_in_html(ExpectedAttributes, Html);
reference_image_ial_renders_html_attributes(_) ->
    false.

-spec reference_image_ial_attaches_mdast_attributes(markdown_ial_generators:reference_image_ial_case()) ->
    boolean().
reference_image_ial_attaches_mdast_attributes({Markdown, Alt, Identifier, Url, Title, ExpectedAttributes}) when
    is_binary(Markdown)
->
    reference_image_ial_attaches_mdast_attributes(
        {Markdown, Alt, Identifier, Url, Title, ExpectedAttributes},
        shortcut
    );
reference_image_ial_attaches_mdast_attributes(_) ->
    false.

-spec reference_image_ial_attaches_mdast_attributes(
    markdown_ial_generators:reference_image_ial_case(),
    markdown_mdast_reference:kind()
) -> boolean().
reference_image_ial_attaches_mdast_attributes({Markdown, Alt, Identifier, Url, Title, ExpectedAttributes}, Kind) when
    is_binary(Markdown)
->
    Options = markdown_parse_options:default(#{extensions => [markdown_ial]}),
    {ok, Root} = markdown:to_mdast(Markdown, Options),
    case reference_image_nodes(Root) of
        {some, {Definition, ImageReference}} ->
            definition_matches(Identifier, Url, Title, Definition) andalso
                image_reference_matches(Alt, Identifier, Kind, ImageReference) andalso
                markdown_ial:attributes(ImageReference) =:= ExpectedAttributes;
        none ->
            false
    end;
reference_image_ial_attaches_mdast_attributes(_, _) ->
    false.

-spec block_tag_in_html(markdown_ial_generators:block_kind(), binary()) -> boolean().
block_tag_in_html(paragraph, Html) ->
    binary:match(Html, <<"<p">>) =/= nomatch;
block_tag_in_html({heading, Depth}, Html) ->
    DepthBin = integer_to_binary(Depth),
    binary:match(Html, <<"<h", DepthBin/bytes>>) =/= nomatch.

-spec span_target_in_html(markdown_ial_generators:span_target(), binary()) -> boolean().
span_target_in_html({link, Label, Url}, Html) ->
    binary:match(Html, <<"<a">>) =/= nomatch andalso
        binary:match(Html, <<" href=\"", Url/bytes, "\"">>) =/= nomatch andalso
        binary:match(Html, Label) =/= nomatch;
span_target_in_html({image, Alt, Url}, Html) ->
    binary:match(Html, <<"<img">>) =/= nomatch andalso
        binary:match(Html, <<" src=\"", Url/bytes, "\"">>) =/= nomatch andalso
        binary:match(Html, <<" alt=\"", Alt/bytes, "\"">>) =/= nomatch;
span_target_in_html({inline_code, Code}, Html) ->
    binary:match(Html, <<"<code">>) =/= nomatch andalso
        binary:match(Html, Code) =/= nomatch.

-spec image_reference_in_html(Alt, Url, Title, Html) -> boolean() when
    Alt :: binary(),
    Url :: binary(),
    Title :: binary(),
    Html :: binary().
image_reference_in_html(Alt, Url, Title, Html) ->
    binary:match(Html, <<"<img">>) =/= nomatch andalso
        binary:match(Html, <<" src=\"", Url/bytes, "\"">>) =/= nomatch andalso
        binary:match(Html, <<" alt=\"", Alt/bytes, "\"">>) =/= nomatch andalso
        binary:match(Html, <<" title=\"", Title/bytes, "\"">>) =/= nomatch.

-spec attributes_in_html(markdown_ial:attributes(), binary()) -> boolean().
attributes_in_html(Attributes, Html) ->
    lists:all(fun(Attribute) -> attribute_in_html(Attribute, Html) end, markdown_vec:to_list(Attributes)).

-spec attribute_in_html(markdown_mdast_attribute:t(), binary()) -> boolean().
attribute_in_html(#markdown_mdast_attribute{name = Name, value = Value}, Html) ->
    binary:match(Html, <<" ", Name/bytes, "=\"", Value/bytes, "\"">>) =/= nomatch.

-spec first_root_child(markdown_mdast_node:t()) -> markdown_option:t(markdown_mdast_node:t()).
first_root_child(#markdown_mdast_node{inner = #markdown_mdast_root{children = Children}}) ->
    case markdown_vec:size(Children) of
        1 ->
            markdown_vec:get_option(Children, 0);
        _ ->
            none
    end;
first_root_child(_) ->
    none.

-spec first_paragraph_child(markdown_mdast_node:t()) -> markdown_option:t(markdown_mdast_node:t()).
first_paragraph_child(Root) ->
    case first_root_child(Root) of
        {some, #markdown_mdast_node{inner = #markdown_mdast_paragraph{children = Children}}} ->
            case markdown_vec:size(Children) of
                1 ->
                    markdown_vec:get_option(Children, 0);
                _ ->
                    none
            end;
        _ ->
            none
    end.

-spec reference_image_nodes(markdown_mdast_node:t()) ->
    markdown_option:t({markdown_mdast_node:t(), markdown_mdast_node:t()}).
reference_image_nodes(#markdown_mdast_node{inner = #markdown_mdast_root{children = Children}}) ->
    case markdown_vec:to_list(Children) of
        [Definition = #markdown_mdast_node{inner = #markdown_mdast_definition{}}, Paragraph] ->
            case Paragraph of
                #markdown_mdast_node{inner = #markdown_mdast_paragraph{children = ParagraphChildren}} ->
                    reference_image_child(Definition, ParagraphChildren);
                _ ->
                    none
            end;
        _ ->
            none
    end;
reference_image_nodes(_) ->
    none.

-spec reference_image_child(Definition, Children) ->
    markdown_option:t({markdown_mdast_node:t(), markdown_mdast_node:t()})
when
    Definition :: markdown_mdast_node:t(),
    Children :: markdown_vec:t(markdown_mdast_node:t()).
reference_image_child(Definition, Children) ->
    case markdown_vec:to_list(Children) of
        [ImageReference = #markdown_mdast_node{inner = #markdown_mdast_image_reference{}}] ->
            {some, {Definition, ImageReference}};
        _ ->
            none
    end.

-spec block_kind_matches(markdown_ial_generators:block_kind(), markdown_mdast_node:t()) -> boolean().
block_kind_matches(paragraph, #markdown_mdast_node{inner = #markdown_mdast_paragraph{}}) ->
    true;
block_kind_matches({heading, Depth}, #markdown_mdast_node{inner = #markdown_mdast_heading{depth = Depth}}) ->
    true;
block_kind_matches(_, _) ->
    false.

-spec span_target_matches(markdown_ial_generators:span_target(), markdown_mdast_node:t()) -> boolean().
span_target_matches({link, Label, Url}, #markdown_mdast_node{
    inner = #markdown_mdast_link{children = Children, title = none, url = Url}
}) ->
    child_text(Children) =:= {some, Label};
span_target_matches({image, Alt, Url}, #markdown_mdast_node{
    inner = #markdown_mdast_image{alt = Alt, title = none, url = Url}
}) ->
    true;
span_target_matches({inline_code, Code}, #markdown_mdast_node{
    inner = #markdown_mdast_inline_code{value = Code}
}) ->
    true;
span_target_matches(_, _) ->
    false.

-spec definition_matches(Identifier, Url, Title, markdown_mdast_node:t()) -> boolean() when
    Identifier :: binary(),
    Url :: binary(),
    Title :: binary().
definition_matches(Identifier, Url, Title, #markdown_mdast_node{
    inner = #markdown_mdast_definition{
        identifier = Identifier,
        label = {some, Identifier},
        url = Url,
        title = {some, Title}
    }
}) ->
    true;
definition_matches(_, _, _, _) ->
    false.

-spec image_reference_matches(Alt, Identifier, markdown_mdast_reference:kind(), markdown_mdast_node:t()) ->
    boolean()
when
    Alt :: binary(),
    Identifier :: binary().
image_reference_matches(Alt, Identifier, Kind, #markdown_mdast_node{
    inner = #markdown_mdast_image_reference{
        alt = Alt,
        reference_kind = Kind,
        identifier = Identifier,
        label = {some, Identifier}
    }
}) ->
    true;
image_reference_matches(_, _, _, _) ->
    false.

-spec child_text(markdown_vec:t(markdown_mdast_node:t())) -> markdown_option:t(binary()).
child_text(Children) ->
    case markdown_vec:to_list(Children) of
        [#markdown_mdast_node{inner = #markdown_mdast_text{value = Value}}] ->
            {some, Value};
        _ ->
            none
    end.
