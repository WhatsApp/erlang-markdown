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
-module(markdown_public_api_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_mdast.hrl").
-include_lib("markdown/include/markdown_parser.hrl").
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
    test_parse_accepts_castable_options/1,
    test_parse_uses_default_options/1,
    test_to_html_preserves_newline_convention/1,
    test_to_html_with_options_applies_dangerous_policy/1,
    test_to_html_with_options_returns_mdx_errors/1,
    test_to_mdast_accepts_castable_parse_options/1
]).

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
            test_parse_accepts_castable_options,
            test_parse_uses_default_options,
            test_to_html_preserves_newline_convention,
            test_to_html_with_options_applies_dangerous_policy,
            test_to_html_with_options_returns_mdx_errors,
            test_to_mdast_accepts_castable_parse_options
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

-spec test_parse_accepts_castable_options(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_parse_accepts_castable_options(_Config) ->
    Markdown = <<"~~gone~~"/utf8>>,

    {ok, {KeywordEvents, KeywordState}} = markdown:parse(Markdown, [
        {parse, #{constructs => markdown_construct_options:gfm()}}
    ]),
    KeywordParseOptions = KeywordState#markdown_parse_state.options,
    ?assertEqual(
        markdown_construct_options:gfm(),
        KeywordParseOptions#markdown_parse_options.constructs,
        "keyword options should be cast into parse options"
    ),
    assert_event_name(gfm_strikethrough, KeywordEvents, "keyword options should enable GFM strikethrough"),

    {ok, {MapEvents, MapState}} = markdown:parse(Markdown, #{parse => markdown_parse_options:gfm()}),
    ?assertEqual(
        markdown_parse_options:gfm(),
        MapState#markdown_parse_state.options,
        "map options should accept a parse-options record"
    ),
    assert_event_name(gfm_strikethrough, MapEvents, "map options should enable GFM strikethrough"),
    ok.

-spec test_parse_uses_default_options(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_parse_uses_default_options(_Config) ->
    Markdown = <<"# Title\n\nBody"/utf8>>,
    {ok, {Events, ParseState}} = markdown:parse(Markdown),
    {ok, {DefaultEvents, DefaultParseState}} = markdown:parse(Markdown, markdown_options:default()),
    ?assert(markdown_vec:size(Events) > 0, "parse/1 should return parser events"),
    ?assertEqual(Markdown, markdown_parse_state:bytes(ParseState), "parse/1 should preserve the input bytes"),
    ?assertEqual(DefaultEvents, Events, "parse/1 should delegate to default options"),
    ?assertEqual(DefaultParseState, ParseState, "parse/1 should use the same parse state as explicit defaults"),
    ok.

-spec test_to_html_preserves_newline_convention(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_to_html_preserves_newline_convention(_Config) ->
    ?assertEqual(
        {ok, <<"<h1>Title</h1>"/utf8>>},
        markdown:to_html(<<"# Title"/utf8>>),
        "input without a final newline should render without a final HTML newline"
    ),
    ?assertEqual(
        {ok, <<"<h1>Title</h1>\n"/utf8>>},
        markdown:to_html(<<"# Title\n"/utf8>>),
        "input with a final newline should preserve the final HTML newline"
    ),
    ?assertEqual(
        {ok, <<"<blockquote>\n<p>quote</p>\n</blockquote>"/utf8>>},
        markdown:to_html(<<"> quote"/utf8>>),
        "synthetic block line endings should use the project default newline"
    ),
    ok.

-spec test_to_html_with_options_applies_dangerous_policy(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_to_html_with_options_applies_dangerous_policy(_Config) ->
    Markdown = <<"<span>ok</span> <javascript:alert(1)>"/utf8>>,
    ?assertEqual(
        {ok, <<"<p>&lt;span&gt;ok&lt;/span&gt; <a href=\"\">javascript:alert(1)</a></p>"/utf8>>},
        markdown:to_html(Markdown),
        "default HTML rendering should escape raw HTML and drop dangerous protocols"
    ),
    ?assertEqual(
        {ok, <<"<p><span>ok</span> <a href=\"javascript:alert(1)\">javascript:alert(1)</a></p>"/utf8>>},
        markdown:to_html_with_options(Markdown, #{
            compile => #{
                allow_dangerous_html => true,
                allow_dangerous_protocol => true
            }
        }),
        "castable compile options should allow trusted HTML and protocols"
    ),
    ok.

-spec test_to_html_with_options_returns_mdx_errors(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_to_html_with_options_returns_mdx_errors(_Config) ->
    {error, Message = #markdown_message{}} =
        markdown:to_html_with_options(<<"a {b c"/utf8>>, markdown_options:mdx(#{})),
    ?assertEqual(
        <<
            "1:7: Unexpected end of file in expression, expected a corresponding closing brace for `{` ",
            "(erlang-markdown:unexpected-eof)"
        >>,
        markdown_message:format(Message),
        "MDX parser messages should be returned to the caller"
    ),
    ok.

-spec test_to_mdast_accepts_castable_parse_options(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_to_mdast_accepts_castable_parse_options(_Config) ->
    {ok, Root = #markdown_mdast_node{inner = #markdown_mdast_root{}}} = markdown:to_mdast(
        <<"~~gone~~"/utf8>>,
        #{constructs => markdown_construct_options:gfm()}
    ),
    [Paragraph] = node_children(Root),
    [Delete] = node_children(Paragraph),
    [Text] = node_children(Delete),
    ?assertMatch(
        #markdown_mdast_node{inner = #markdown_mdast_paragraph{}},
        Paragraph,
        "GFM strikethrough should be inside a paragraph"
    ),
    ?assertMatch(
        #markdown_mdast_node{inner = #markdown_mdast_delete{}},
        Delete,
        "castable parse options should enable a GFM delete node"
    ),
    ?assertMatch(
        #markdown_mdast_node{inner = #markdown_mdast_text{value = <<"gone"/utf8>>}},
        Text,
        "the delete node should preserve its text child"
    ),
    ok.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec assert_event_name(Name, Events, Message) -> ok when
    Name :: markdown_event:name(),
    Events :: markdown_vec:t(markdown_event:t()),
    Message :: string().
assert_event_name(Name, Events, Message) ->
    ?assert(lists:member(Name, event_names(Events)), Message),
    ok.

-spec event_names(Events) -> Names when Events :: markdown_vec:t(markdown_event:t()), Names :: [markdown_event:name()].
event_names(Events) ->
    [Name || #markdown_event{name = Name} <- markdown_vec:to_list(Events)].

-spec node_children(Node) -> Children when
    Node :: markdown_mdast_node:t(),
    Children :: [markdown_mdast_node:t()].
node_children(Node = #markdown_mdast_node{}) ->
    {some, Children} = markdown_mdast_node:children(Node),
    markdown_vec:to_list(Children).
