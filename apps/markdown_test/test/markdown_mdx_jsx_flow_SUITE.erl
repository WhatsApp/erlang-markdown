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
-module(markdown_mdx_jsx_flow_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_mdast.hrl").
-include_lib("markdown/include/markdown_util.hrl").
-include_lib("markdown/include/markdown_vec.hrl").
-include_lib("stdlib/include/assert.hrl").

-behaviour(ct_suite).

%% ct_suite callbacks
-export([
    all/0,
    groups/0,
    init_per_suite/1,
    end_per_suite/1,
    init_per_group/2,
    end_per_group/2
]).

%% Test Cases
-export([
    test_mdx_jsx_flow_adjacent_tags_and_expression/1,
    test_mdx_jsx_flow_attribute_variants/1,
    test_mdx_jsx_flow_compile_context_errors/1,
    test_mdx_jsx_flow_fragments_and_closing_tags/1,
    test_mdx_jsx_flow_member_and_local_names/1,
    test_mdx_jsx_flow_multiline_whitespace/1,
    test_mdx_jsx_flow_user_facing_errors/1
]).

%% Macros
-define(swc,
    markdown_options:mdx(#{
        parse => #{
            mdx_expression_parse => {some, fun markdown_test_utils_swc:parse_expression/2},
            mdx_esm_parse => {some, fun markdown_test_utils_swc:parse_esm/1}
        }
    })
).
-define(swc_parse,
    markdown_parse_options:mdx(#{
        mdx_expression_parse => {some, fun markdown_test_utils_swc:parse_expression/2},
        mdx_esm_parse => {some, fun markdown_test_utils_swc:parse_esm/1}
    })
).

%%%=============================================================================
%%% ct_suite callbacks
%%%=============================================================================

-spec all() -> markdown_test:all().
all() ->
    [
        {group, static}
    ].

-spec groups() -> markdown_test:groups().
groups() ->
    [
        {static, [parallel], [
            test_mdx_jsx_flow_adjacent_tags_and_expression,
            test_mdx_jsx_flow_attribute_variants,
            test_mdx_jsx_flow_compile_context_errors,
            test_mdx_jsx_flow_fragments_and_closing_tags,
            test_mdx_jsx_flow_member_and_local_names,
            test_mdx_jsx_flow_multiline_whitespace,
            test_mdx_jsx_flow_user_facing_errors
        ]}
    ].

-spec init_per_suite(Config :: ct_suite:ct_config()) -> markdown_test:init_per_suite().
init_per_suite(Config) ->
    Config.

-spec end_per_suite(Config :: ct_suite:ct_config()) -> markdown_test:end_per_suite().
end_per_suite(_Config) ->
    ok.

-spec init_per_group(GroupName :: ct_suite:ct_groupname(), Config :: ct_suite:ct_config()) ->
    markdown_test:init_per_group().
init_per_group(_Group, Config) ->
    Config.

-spec end_per_group(GroupName :: ct_suite:ct_groupname(), Config :: ct_suite:ct_config()) ->
    markdown_test:end_per_group().
end_per_group(_Group, _Config) ->
    ok.

%%%=============================================================================
%%% Test Cases
%%%=============================================================================

-spec test_mdx_jsx_flow_adjacent_tags_and_expression(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdx_jsx_flow_adjacent_tags_and_expression(_Config) ->
    Markdown = <<"<A /> <B /> {value}\n">>,
    [First, Second, Expression] = root_children(Markdown),
    assert_flow_name(First, {some, <<"A">>}),
    assert_flow_name(Second, {some, <<"B">>}),
    #markdown_mdast_node{
        inner = #markdown_mdast_mdx_flow_expression{
            value = <<"value">>,
            position = {some, _},
            stops = Stops
        }
    } = Expression,
    assert_non_empty_stops(Stops, "should keep flow expression stop data after JSX flow"),
    ?assertEqual(
        {ok, <<>>},
        markdown:to_html_with_options(Markdown, ?swc),
        "should drop JSX flow and flow expression nodes from plain HTML output"
    ),
    ok.

-spec test_mdx_jsx_flow_attribute_variants(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdx_jsx_flow_attribute_variants(_Config) ->
    [Element] = root_children(<<"<svg:path ns:name=\"one\" data-id={value} {...props} />\n">>),
    Flow = flow_element(Element),
    ?assertEqual({some, <<"svg:path">>}, Flow#markdown_mdast_mdx_jsx_flow_element.name),
    [LocalName, ValueExpression, SpreadExpression] =
        markdown_vec:to_list(Flow#markdown_mdast_mdx_jsx_flow_element.attributes),
    assert_property_literal_attribute(LocalName, <<"ns:name">>, <<"one">>),
    assert_property_expression_attribute(ValueExpression, <<"data-id">>, <<"value">>),
    assert_expression_attribute(SpreadExpression, <<"...props">>),
    ok.

-spec test_mdx_jsx_flow_compile_context_errors(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdx_jsx_flow_compile_context_errors(_Config) ->
    assert_mdast_error(
        <<"<Box>\n">>,
        <<"2:1: Expected a closing tag for `<Box>` (1:1) (erlang-markdown:end-tag-mismatch)">>
    ),
    assert_mdast_error(
        <<"a <Box> b\n">>,
        <<
            "1:10: Expected a closing tag for `<Box>` (1:3) before the end of `paragraph` ",
            "(erlang-markdown:end-tag-mismatch)"
        >>
    ),
    assert_mdast_error(
        <<"<Box>\na </Box>\n">>,
        <<
            "2:3: Expected the closing tag `</Box>` either before the start of `paragraph` (2:1), ",
            "or another opening tag after that start (erlang-markdown:end-tag-mismatch)"
        >>
    ),
    assert_mdast_error(
        <<"<Box></Panel>\n">>,
        <<
            "1:6-1:14: Unexpected closing tag `</Panel>`, expected corresponding closing tag for `<Box>` (1:1) ",
            "(erlang-markdown:end-tag-mismatch)"
        >>
    ),

    Point = markdown_unist_point:new(1, 1, 0),
    Attributes = markdown_vec:new(),
    ?assertEqual(
        <<"<Box>">>,
        markdown_mdast_compile_context:serialize_abbreviated_tag(
            markdown_mdast_jsx_tag:new({some, <<"Box">>}, Attributes, false, false, Point, Point)
        )
    ),
    ?assertEqual(
        <<"</Box>">>,
        markdown_mdast_compile_context:serialize_abbreviated_tag(
            markdown_mdast_jsx_tag:new({some, <<"Box">>}, Attributes, true, false, Point, Point)
        )
    ),
    ?assertEqual(
        <<"<>">>,
        markdown_mdast_compile_context:serialize_abbreviated_tag(
            markdown_mdast_jsx_tag:new(none, Attributes, false, false, Point, Point)
        )
    ),
    ?assertEqual(
        <<"</>">>,
        markdown_mdast_compile_context:serialize_abbreviated_tag(
            markdown_mdast_jsx_tag:new(none, Attributes, true, false, Point, Point)
        )
    ),
    ok.

-spec test_mdx_jsx_flow_fragments_and_closing_tags(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdx_jsx_flow_fragments_and_closing_tags(_Config) ->
    [Fragment] = root_children(<<"<>\nfragment\n</>\n">>),
    assert_flow_name(Fragment, none),
    assert_flow_child_text(Fragment, <<"fragment">>),

    [Element] = root_children(<<"<Box>\nchild\n</Box>\n">>),
    assert_flow_name(Element, {some, <<"Box">>}),
    assert_flow_child_text(Element, <<"child">>),
    ok.

-spec test_mdx_jsx_flow_member_and_local_names(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdx_jsx_flow_member_and_local_names(_Config) ->
    [Member, Local] = root_children(<<"<UI.Box.Sub />\n<svg:path />\n">>),
    assert_flow_name(Member, {some, <<"UI.Box.Sub">>}),
    assert_flow_name(Local, {some, <<"svg:path">>}),
    ok.

-spec test_mdx_jsx_flow_multiline_whitespace(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdx_jsx_flow_multiline_whitespace(_Config) ->
    Markdown = <<"<Box\n  title=\"alpha\nbravo\"\n/>\n<Box", 194, 160, "title=\"x\" />\n">>,
    [Multiline, UnicodeWhitespace] = root_children(Markdown),
    [MultilineTitle] = attributes(Multiline),
    assert_property_literal_attribute(MultilineTitle, <<"title">>, <<"alpha\nbravo">>),
    [UnicodeTitle] = attributes(UnicodeWhitespace),
    assert_property_literal_attribute(UnicodeTitle, <<"title">>, <<"x">>),
    ok.

-spec test_mdx_jsx_flow_user_facing_errors(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdx_jsx_flow_user_facing_errors(_Config) ->
    CommentMessage = <<
        "1:2: Unexpected character `!` (U+0021) before name , expected a character that can start a name, such as a letter, ",
        "`$`, or `_` (note: to create a comment in MDX, use `{/* text */}`) ",
        "(erlang-markdown:unexpected-character)"
    >>,
    ElementAttributeMessage = <<
        "1:12: Unexpected character `<` (U+003C) before attribute value , expected a character that can start ",
        "an attribute value, such as `\"`, `'`, or `{` (note: to use an element or fragment as a prop value in ",
        "MDX, use `{<element />}`) (erlang-markdown:unexpected-character)"
    >>,
    OpenQuoteMessage = <<
        "1:17: Unexpected end of file in attribute value , expected a corresponding closing quote `\"` (U+0022) ",
        "(erlang-markdown:unexpected-eof)"
    >>,
    LazyLineMessage = <<
        "2:1: Unexpected lazy line in jsx in container, expected line to be prefixed with `>` when in a block ",
        "quote, whitespace when in a list, etc (erlang-markdown:unexpected-lazy)"
    >>,
    ?assertEqual(
        {ok, <<"<p>&lt; Box /&gt;</p>\n">>},
        markdown:to_html_with_options(<<"< Box />\n">>, ?swc),
        "should treat whitespace after `<` as text instead of JSX"
    ),
    assert_html_parse_error(
        <<"<!---->\n">>,
        CommentMessage,
        "should explain MDX comment syntax for HTML-style comments"
    ),
    assert_html_parse_error(
        <<"<Box value=<Span /> />\n">>,
        ElementAttributeMessage,
        "should explain expression wrapping for element-valued attributes"
    ),
    assert_html_parse_error(
        <<"<Box title=\"open\n">>,
        OpenQuoteMessage,
        "should report unterminated literal attribute values"
    ),
    assert_html_parse_error(
        <<"> <Box\ncontinued />\n">>,
        LazyLineMessage,
        "should reject lazy continuation lines inside JSX flow tags"
    ),
    ok.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec root_children(Bytes) -> Children when Bytes :: unicode:unicode_binary(), Children :: [markdown_mdast_node:t()].
root_children(Bytes) ->
    {ok, #markdown_mdast_node{inner = #markdown_mdast_root{children = Children}}} = markdown:to_mdast(
        Bytes, ?swc_parse
    ),
    markdown_vec:to_list(Children).

-spec assert_mdast_error(Bytes, Expected) -> ok when
    Bytes :: unicode:unicode_binary(), Expected :: unicode:unicode_binary().
assert_mdast_error(Bytes, Expected) ->
    {error, Message} = markdown:to_mdast(Bytes, ?swc_parse),
    ?assertEqual(Expected, markdown_message:format(Message)),
    ok.

-spec assert_html_parse_error(Bytes, Expected, Comment) -> ok when
    Bytes :: unicode:unicode_binary(), Expected :: unicode:unicode_binary(), Comment :: string().
assert_html_parse_error(Bytes, Expected, Comment) ->
    {error, Message} = markdown:to_html_with_options(Bytes, ?swc),
    ?assertEqual(Expected, markdown_message:format(Message), Comment),
    ok.

-spec node_children(Node) -> Children when Node :: markdown_mdast_node:t(), Children :: [markdown_mdast_node:t()].
node_children(Node = #markdown_mdast_node{}) ->
    {some, Children} = markdown_mdast_node:children(Node),
    markdown_vec:to_list(Children).

-spec flow_element(Node) -> FlowElement when
    Node :: markdown_mdast_node:t(), FlowElement :: markdown_mdast_mdx_jsx_flow_element:t().
flow_element(#markdown_mdast_node{inner = FlowElement = #markdown_mdast_mdx_jsx_flow_element{}}) ->
    FlowElement.

-spec attributes(Node) -> Attributes when
    Node :: markdown_mdast_node:t(), Attributes :: [markdown_mdast_attribute_content:t()].
attributes(Node) ->
    Flow = flow_element(Node),
    markdown_vec:to_list(Flow#markdown_mdast_mdx_jsx_flow_element.attributes).

-spec assert_flow_name(Node, ExpectedName) -> ok when
    Node :: markdown_mdast_node:t(), ExpectedName :: markdown_option:t(unicode:unicode_binary()).
assert_flow_name(Node, ExpectedName) ->
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_mdx_jsx_flow_element{
                name = ExpectedName,
                position = {some, _}
            }
        },
        Node,
        "should keep the JSX flow element name"
    ),
    ok.

-spec assert_flow_child_text(Node, Text) -> ok when
    Node :: markdown_mdast_node:t(), Text :: unicode:unicode_binary().
assert_flow_child_text(Node, Text) ->
    [Paragraph] = node_children(Node),
    [TextNode] = node_children(Paragraph),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = Text,
                position = {some, _}
            }
        },
        TextNode,
        "should keep JSX flow element child text"
    ),
    ok.

-spec assert_property_literal_attribute(AttributeContent, Name, Value) -> ok when
    AttributeContent :: markdown_mdast_attribute_content:t(),
    Name :: unicode:unicode_binary(),
    Value :: unicode:unicode_binary().
assert_property_literal_attribute(AttributeContent, Name, Value) ->
    ?assertMatch(
        #markdown_mdast_attribute_content{
            inner =
                {property, #markdown_mdast_mdx_jsx_attribute{
                    name = Name,
                    value = {some, #markdown_mdast_attribute_value{inner = {literal, Value}}}
                }}
        },
        AttributeContent,
        "should keep JSX literal attribute values"
    ),
    ok.

-spec assert_property_expression_attribute(AttributeContent, Name, Value) -> ok when
    AttributeContent :: markdown_mdast_attribute_content:t(),
    Name :: unicode:unicode_binary(),
    Value :: unicode:unicode_binary().
assert_property_expression_attribute(AttributeContent, Name, Value) ->
    #markdown_mdast_attribute_content{
        inner =
            {property, #markdown_mdast_mdx_jsx_attribute{
                name = Name,
                value =
                    {some, #markdown_mdast_attribute_value{
                        inner =
                            {expression, #markdown_mdast_attribute_value_expression{
                                value = Value,
                                stops = Stops
                            }}
                    }}
            }}
    } = AttributeContent,
    assert_non_empty_stops(Stops, "should keep JSX attribute value expression stop data"),
    ok.

-spec assert_expression_attribute(AttributeContent, Value) -> ok when
    AttributeContent :: markdown_mdast_attribute_content:t(), Value :: unicode:unicode_binary().
assert_expression_attribute(AttributeContent, Value) ->
    #markdown_mdast_attribute_content{
        inner = {expression, #markdown_mdast_mdx_jsx_expression_attribute{value = Value, stops = Stops}}
    } = AttributeContent,
    assert_non_empty_stops(Stops, "should keep JSX expression attribute stop data"),
    ok.

-spec assert_non_empty_stops(Stops, Message) -> ok when
    Stops :: markdown_vec:t(markdown_mdast_stop:t()), Message :: string().
assert_non_empty_stops(Stops = #markdown_vec{}, Message) ->
    ?assert(markdown_vec:size(Stops) > 0, Message),
    ok.
