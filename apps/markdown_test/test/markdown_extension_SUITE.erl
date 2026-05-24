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
-module(markdown_extension_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_mdast.hrl").
-include_lib("markdown/include/markdown_event.hrl").
-include_lib("markdown/include/markdown_parser.hrl").
-include_lib("markdown/include/markdown_util.hrl").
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
    test_extension_default_literal_behavior/1,
    test_extension_duplicate_rejection/1,
    test_extension_event_name_validation/1,
    test_extension_html_flow_hook/1,
    test_extension_html_text_hook/1,
    test_extension_ial_html/1,
    test_extension_ial_mdast/1,
    test_extension_mdast_flow_hook/1,
    test_extension_mdast_no_base_fields/1,
    test_extension_mdast_text_hook/1,
    test_extension_no_annotations_by_default/1,
    test_extension_option_rejection/1,
    test_extension_parser_flow_hook/1,
    test_extension_parser_text_hook/1,
    test_extension_registry_order/1
]).

%% Macros
-define(ial, markdown_options:default(#{extensions => [markdown_ial]})).
-define(ial_parse, markdown_parse_options:default(#{extensions => [markdown_ial]})).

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
            test_extension_default_literal_behavior,
            test_extension_duplicate_rejection,
            test_extension_event_name_validation,
            test_extension_html_flow_hook,
            test_extension_html_text_hook,
            test_extension_ial_html,
            test_extension_ial_mdast,
            test_extension_mdast_flow_hook,
            test_extension_mdast_no_base_fields,
            test_extension_mdast_text_hook,
            test_extension_no_annotations_by_default,
            test_extension_option_rejection,
            test_extension_parser_flow_hook,
            test_extension_parser_text_hook,
            test_extension_registry_order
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

-spec test_extension_default_literal_behavior(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_extension_default_literal_behavior(_Config) ->
    ?assertEqual(
        {ok, <<"<p>text\n{:.red}</p>\n"/utf8>>},
        markdown:to_html(<<"text\n{:.red}\n"/utf8>>),
        "should leave IAL-looking input literal without the IAL extension"
    ).

-spec test_extension_duplicate_rejection(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_extension_duplicate_rejection(_Config) ->
    ?assertError(
        badarg,
        markdown_extension_registry:new([
            markdown_extension_test_alpha,
            {markdown_extension_test_alpha, #{mode => strict}}
        ]),
        "should reject duplicate extension modules"
    ).

-spec test_extension_event_name_validation(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_extension_event_name_validation(_Config) ->
    Name = {extension, markdown_extension_test_alpha, marker},
    Point = markdown_point:new(1, 1, 0, 0),
    Event = markdown_event:new(enter, Name, Point, none),
    ?assertMatch(#markdown_event{kind = enter, name = Name, point = Point, link = none}, Event),
    ?assertNot(markdown_event:is_void(Name), "extension events should not be void by default"),
    ?assertNot(
        ?is_markdown_event_name({extension, markdown_extension_test_alpha, <<"marker">>}),
        "should reject non-atom extension event names"
    ).

-spec test_extension_html_flow_hook(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_extension_html_flow_hook(_Config) ->
    Options = markdown_options:default(#{extensions => [markdown_extension_test_parser]}),
    ?assertEqual(
        {ok, <<"<div data-extension=\"flow\"></div>\n">>},
        markdown:to_html_with_options(<<"%\n">>, Options),
        "should render extension flow events through HTML hooks"
    ),
    ?assertEqual(
        {ok, <<"<p>%</p>\n">>},
        markdown:to_html(<<"%\n">>),
        "should keep extension HTML hooks opt-in"
    ).

-spec test_extension_html_text_hook(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_extension_html_text_hook(_Config) ->
    Options = markdown_options:default(#{extensions => [markdown_extension_test_parser]}),
    ?assertEqual(
        {ok, <<"<p>a <span data-extension=\"text\"></span> b</p>\n">>},
        markdown:to_html_with_options(<<"a ^ b\n">>, Options),
        "should render extension text events through HTML hooks"
    ),
    ?assertEqual(
        {ok, <<"<p>a ^ b</p>\n">>},
        markdown:to_html(<<"a ^ b\n">>),
        "should keep extension text HTML hooks opt-in"
    ).

-spec test_extension_ial_html(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_extension_ial_html(_Config) ->
    ?assertEqual(
        {ok, <<"<p class=\"red\">text</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"text\n{:.red}\n"/utf8>>, ?ial),
        "should enable IAL HTML through top-level extensions"
    ).

-spec test_extension_ial_mdast(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_extension_ial_mdast(_Config) ->
    {ok, #markdown_mdast_node{inner = #markdown_mdast_root{children = Children}}} =
        markdown:to_mdast(<<"text\n{:.red}\n"/utf8>>, ?ial_parse),
    Paragraph = markdown_vec:get(Children, 0),
    Attributes = ?'vec!'([
        markdown_mdast_attribute:new(<<"class">>, <<"red">>)
    ]),
    ?assertEqual(
        Attributes,
        markdown_ial:attributes(Paragraph),
        "should enable IAL Mdast annotations through parse extensions"
    ).

-spec test_extension_mdast_flow_hook(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_extension_mdast_flow_hook(_Config) ->
    ParseOptions = markdown_parse_options:default(#{extensions => [markdown_extension_test_parser]}),
    {ok, Root} = markdown:to_mdast(<<"%\n">>, ParseOptions),
    ?assertEqual(
        #{flow_marker => true},
        extension_annotation(Root),
        "should attach Mdast annotations from extension flow events"
    ).

-spec test_extension_mdast_no_base_fields(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_extension_mdast_no_base_fields(_Config) ->
    ?assertNot(
        lists:member(markdown_extension_test_parser, record_info(fields, markdown_mdast_paragraph)),
        "should not add extension-specific fields to base Mdast paragraph records"
    ),
    ?assertNot(
        lists:member(markdown_extension_test_parser, record_info(fields, markdown_mdast_root)),
        "should not add extension-specific fields to base Mdast root records"
    ).

-spec test_extension_mdast_text_hook(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_extension_mdast_text_hook(_Config) ->
    ParseOptions = markdown_parse_options:default(#{extensions => [markdown_extension_test_parser]}),
    {ok, #markdown_mdast_node{inner = #markdown_mdast_root{children = Children}}} =
        markdown:to_mdast(<<"a ^ b\n">>, ParseOptions),
    Paragraph = markdown_vec:get(Children, 0),
    ?assertEqual(
        #{text_marker => true},
        extension_annotation(Paragraph),
        "should attach Mdast annotations from extension text events"
    ).

-spec test_extension_no_annotations_by_default(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_extension_no_annotations_by_default(_Config) ->
    ParseOptions = markdown_parse_options:default(#{extensions => [markdown_extension_test_alpha]}),
    {ok, #markdown_mdast_node{inner = #markdown_mdast_root{children = Children}}} =
        markdown:to_mdast(<<"text\n"/utf8>>, ParseOptions),
    Paragraph = markdown_vec:get(Children, 0),
    ?assertEqual(
        #{},
        markdown_mdast_node:annotations(Paragraph),
        "should not annotate nodes for extensions that do not attach payloads"
    ).

-spec test_extension_option_rejection(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_extension_option_rejection(_Config) ->
    ?assertError(
        badarg,
        markdown_extension_registry:new([{markdown_extension_test_reject, #{allow => false}}]),
        "should reject extension options through init/1"
    ),
    ?assertEqual(
        [markdown_extension_test_reject],
        markdown_extension_registry:modules(
            markdown_extension_registry:new([{markdown_extension_test_reject, #{allow => true}}])
        ),
        "should accept extension options that pass init/1"
    ).

-spec test_extension_parser_flow_hook(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_extension_parser_flow_hook(_Config) ->
    Name = {extension, markdown_extension_test_parser, flow_marker},
    ?assert(
        has_event_name(
            <<"%\n">>, markdown_parse_options:default(#{extensions => [markdown_extension_test_parser]}), Name
        ),
        "should emit extension flow events"
    ),
    ?assertNot(
        has_event_name(<<"%\n">>, markdown_parse_options:default(), Name),
        "should keep extension flow hooks opt-in"
    ).

-spec test_extension_parser_text_hook(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_extension_parser_text_hook(_Config) ->
    Name = {extension, markdown_extension_test_parser, text_marker},
    ?assert(
        has_event_name(
            <<"a ^ b\n">>, markdown_parse_options:default(#{extensions => [markdown_extension_test_parser]}), Name
        ),
        "should emit extension text events"
    ),
    ?assertNot(
        has_event_name(<<"a ^ b\n">>, markdown_parse_options:default(), Name),
        "should keep extension text hooks opt-in"
    ).

-spec test_extension_registry_order(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_extension_registry_order(_Config) ->
    Modules = [markdown_extension_test_alpha, markdown_extension_test_bravo],
    Registry = markdown_extension_registry:new(Modules),
    ?assertEqual(Modules, markdown_extension_registry:modules(Registry), "should preserve registry order"),
    #markdown_options{
        parse = #markdown_parse_options{extensions = ParseExtensions},
        compile = #markdown_compile_options{extensions = CompileExtensions}
    } = markdown_options:default(#{extensions => Modules}),
    ?assertEqual(Modules, markdown_extension_registry:modules(ParseExtensions), "should distribute to parse options"),
    ?assertEqual(
        Modules,
        markdown_extension_registry:modules(CompileExtensions),
        "should distribute to compile options"
    ).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec event_names(Markdown, ParseOptions) -> Names when
    Markdown :: unicode:unicode_binary(),
    ParseOptions :: markdown_parse_options:t(),
    Names :: [markdown_event:name()].
event_names(Markdown, ParseOptions) ->
    {ok, {Events, _ParseState}} = markdown_parser:parse(Markdown, ParseOptions),
    [Name || #markdown_event{name = Name} <- markdown_vec:to_list(Events)].

%% @private
-spec extension_annotation(Node) -> Payload when
    Node :: markdown_mdast_node:t(),
    Payload :: dynamic().
extension_annotation(Node) ->
    {some, Payload} = markdown_mdast_node:annotation_get(Node, markdown_extension_test_parser),
    Payload.

%% @private
-spec has_event_name(Markdown, ParseOptions, Name) -> boolean() when
    Markdown :: unicode:unicode_binary(),
    ParseOptions :: markdown_parse_options:t(),
    Name :: markdown_event:name().
has_event_name(Markdown, ParseOptions, Name) ->
    lists:member(Name, event_names(Markdown, ParseOptions)).
