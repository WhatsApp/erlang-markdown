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
-module(markdown_options_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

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
    test_compile_options_casting_and_html_effects/1,
    test_construct_options_profiles_and_overlays/1,
    test_options_profiles_and_extension_distribution/1,
    test_parse_options_casting_and_math_effects/1,
    test_top_level_cast_helpers_preserve_profile_context/1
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
            test_compile_options_casting_and_html_effects,
            test_construct_options_profiles_and_overlays,
            test_options_profiles_and_extension_distribution,
            test_parse_options_casting_and_math_effects,
            test_top_level_cast_helpers_preserve_profile_context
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

-spec test_compile_options_casting_and_html_effects(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_compile_options_casting_and_html_effects(_Config) ->
    Gfm = markdown_compile_options:gfm(#{allow_dangerous_html => true}),
    ?assertEqual(true, Gfm#markdown_compile_options.gfm_tagfilter, "GFM compile profile should enable tagfilter"),
    ?assertEqual(
        true,
        Gfm#markdown_compile_options.allow_dangerous_html,
        "map overlays should update compile options"
    ),

    Extended = markdown_compile_options:new(
        [
            {allow_dangerous_protocol, true},
            {allow_any_img_src, true}
        ],
        #{extend => Gfm}
    ),
    ?assertEqual(true, Extended#markdown_compile_options.gfm_tagfilter, "record extension should preserve GFM"),
    ?assertEqual(
        true,
        Extended#markdown_compile_options.allow_dangerous_protocol,
        "keyword overlays should update compile options"
    ),
    ?assertEqual(
        true,
        Extended#markdown_compile_options.allow_any_img_src,
        "keyword overlays should update image protocol policy"
    ),
    ?assertEqual(Extended, markdown_compile_options:new(Extended), "records should pass through unchanged"),

    Put = markdown_compile_options:put(
        Extended,
        gfm_footnote_label_attributes,
        {some, <<"class=\"footnote-heading\"">>}
    ),
    Put2 = markdown_compile_options:put(Put, gfm_task_list_item_checkable, true, #{extend => gfm}),
    ?assertEqual(
        {some, <<"class=\"footnote-heading\"">>},
        Put2#markdown_compile_options.gfm_footnote_label_attributes,
        "put/3 should cast optional binary compile values"
    ),
    ?assertEqual(
        true,
        Put2#markdown_compile_options.gfm_task_list_item_checkable,
        "put/4 should set boolean compile values"
    ),

    ?assertEqual(
        {ok, <<"<blockquote>\r\n<p>a</p>\r\n</blockquote>"/utf8>>},
        markdown:to_html_with_options(
            <<"> a"/utf8>>,
            markdown_options:default(#{compile => #{default_line_ending => carriage_return_line_feed}})
        ),
        "default_line_ending should affect generated block HTML line endings"
    ),
    ?assertEqual(
        {ok, <<"&lt;iframe>"/utf8>>},
        markdown:to_html_with_options(
            <<"<iframe>"/utf8>>,
            markdown_options:gfm(#{compile => #{allow_dangerous_html => true}})
        ),
        "GFM compile options should tagfilter dangerous raw HTML names"
    ),

    {ok, FootnoteHtml} = markdown:to_html_with_options(
        <<"N.[^a]\n\n[^a]: body"/utf8>>,
        markdown_options:gfm(#{
            compile => #{
                gfm_footnote_label => {some, <<"Notes">>},
                gfm_footnote_back_label => {some, <<"Back">>},
                gfm_footnote_clobber_prefix => {some, <<>>}
            }
        })
    ),
    assert_contains(
        FootnoteHtml,
        <<"<h2 id=\"footnote-label\" class=\"sr-only\">Notes</h2>">>,
        "custom footnote label should render in the footnote section"
    ),
    assert_contains(
        FootnoteHtml,
        <<"aria-label=\"Back\"">>,
        "custom footnote back label should render on backrefs"
    ),
    assert_contains(FootnoteHtml, <<"href=\"#fn-a\"">>, "custom clobber prefix should affect footnote ids"),
    ok.

-spec test_construct_options_profiles_and_overlays(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_construct_options_profiles_and_overlays(_Config) ->
    Commonmark = markdown_construct_options:commonmark([]),
    ?assertEqual(markdown_construct_options:commonmark(), Commonmark, "empty overlays should preserve CommonMark"),
    ?assertEqual(true, Commonmark#markdown_construct_options.autolink, "CommonMark should enable autolinks"),
    ?assertEqual(
        false,
        Commonmark#markdown_construct_options.gfm_table,
        "CommonMark should leave GFM constructs disabled"
    ),

    Default = markdown_construct_options:default([{attribute_list_flow, true}]),
    ?assertEqual(true, Default#markdown_construct_options.heading_atx, "default should inherit CommonMark"),
    ?assertEqual(
        true,
        Default#markdown_construct_options.attribute_list_flow,
        "keyword overlays should update construct options"
    ),

    Gfm = markdown_construct_options:gfm(#{gfm_table => false, code_indented => false}),
    ?assertEqual(true, Gfm#markdown_construct_options.gfm_strikethrough, "GFM should enable strikethrough"),
    ?assertEqual(false, Gfm#markdown_construct_options.gfm_table, "map overlays should override GFM defaults"),
    ?assertEqual(false, Gfm#markdown_construct_options.code_indented, "map overlays should update base constructs"),

    Mdx = markdown_construct_options:mdx([{math_text, true}]),
    ?assertEqual(false, Mdx#markdown_construct_options.html_flow, "MDX should disable CommonMark raw HTML flow"),
    ?assertEqual(true, Mdx#markdown_construct_options.mdx_jsx_flow, "MDX should enable JSX flow"),
    ?assertEqual(true, Mdx#markdown_construct_options.math_text, "keyword overlays should compose with MDX"),

    Overlay = markdown_construct_options:new(#{mdx_expression_text => true}, #{extend => Commonmark}),
    ?assertEqual(true, Overlay#markdown_construct_options.mdx_expression_text, "record extension should be reusable"),
    ?assertEqual(false, Overlay#markdown_construct_options.mdx_jsx_flow, "record extension should not imply MDX"),
    ?assertEqual(Overlay, markdown_construct_options:new(Overlay), "records should pass through unchanged"),

    Toggled = enable_constructs(
        [
            gfm_autolink_literal,
            gfm_footnote_definition,
            gfm_label_start_footnote,
            gfm_strikethrough,
            gfm_table,
            gfm_task_list_item,
            mdx_esm,
            mdx_expression_text,
            mdx_jsx_flow,
            mdx_jsx_text
        ],
        Commonmark
    ),
    ?assertEqual(true, Toggled#markdown_construct_options.gfm_autolink_literal),
    ?assertEqual(true, Toggled#markdown_construct_options.gfm_footnote_definition),
    ?assertEqual(true, Toggled#markdown_construct_options.gfm_label_start_footnote),
    ?assertEqual(true, Toggled#markdown_construct_options.gfm_strikethrough),
    ?assertEqual(true, Toggled#markdown_construct_options.gfm_table),
    ?assertEqual(true, Toggled#markdown_construct_options.gfm_task_list_item),
    ?assertEqual(true, Toggled#markdown_construct_options.mdx_esm),
    ?assertEqual(true, Toggled#markdown_construct_options.mdx_expression_text),
    ?assertEqual(true, Toggled#markdown_construct_options.mdx_jsx_flow),
    ?assertEqual(true, Toggled#markdown_construct_options.mdx_jsx_text),
    WithoutGfmTable = markdown_construct_options:put(Toggled, gfm_table, false, #{extend => default}),
    ?assertEqual(false, WithoutGfmTable#markdown_construct_options.gfm_table, "put/4 should update construct options"),
    ok.

-spec test_options_profiles_and_extension_distribution(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_options_profiles_and_extension_distribution(_Config) ->
    Commonmark = markdown_options:commonmark([]),
    ?assertEqual(
        markdown_construct_options:commonmark(),
        (Commonmark#markdown_options.parse)#markdown_parse_options.constructs,
        "top-level CommonMark should use CommonMark parse constructs"
    ),
    ?assertEqual(
        markdown_compile_options:default(),
        Commonmark#markdown_options.compile,
        "top-level CommonMark should use default compile options"
    ),

    Gfm = markdown_options:gfm([]),
    ?assertEqual(
        true,
        ((Gfm#markdown_options.parse)#markdown_parse_options.constructs)#markdown_construct_options.gfm_table,
        "top-level GFM should enable GFM parse constructs"
    ),
    ?assertEqual(
        true,
        (Gfm#markdown_options.compile)#markdown_compile_options.gfm_tagfilter,
        "top-level GFM should enable GFM compile options"
    ),

    Mdx = markdown_options:mdx(#{parse => #{constructs => #{math_text => true}}}),
    ?assertEqual(
        true,
        ((Mdx#markdown_options.parse)#markdown_parse_options.constructs)#markdown_construct_options.mdx_jsx_flow,
        "top-level MDX should enable MDX constructs"
    ),
    ?assertEqual(
        true,
        ((Mdx#markdown_options.parse)#markdown_parse_options.constructs)#markdown_construct_options.math_text,
        "top-level MDX should accept parse overlays"
    ),
    ?assertEqual(
        markdown_compile_options:default(),
        Mdx#markdown_options.compile,
        "top-level MDX should keep default compile behavior"
    ),

    Modules = [markdown_ial, markdown_extension_test_parser],
    WithExtensions = markdown_options:default([
        {extensions, Modules},
        {parse, #{math_text_single_dollar => false}},
        {compile, #{allow_dangerous_html => true}}
    ]),
    #markdown_options{
        parse = #markdown_parse_options{extensions = ParseExtensions, constructs = Constructs},
        compile = #markdown_compile_options{extensions = CompileExtensions, allow_dangerous_html = true}
    } = WithExtensions,
    ?assertEqual(
        Modules, markdown_extension_registry:modules(ParseExtensions), "extensions should reach parse options"
    ),
    ?assertEqual(
        Modules,
        markdown_extension_registry:modules(CompileExtensions),
        "extensions should reach compile options"
    ),
    ?assertEqual(true, Constructs#markdown_construct_options.attribute_list_flow),
    ?assertEqual(true, Constructs#markdown_construct_options.attribute_list_text),

    PutExtensions = markdown_options:put(markdown_options:default(), extensions, Modules),
    ?assertEqual(
        Modules,
        markdown_extension_registry:modules((PutExtensions#markdown_options.parse)#markdown_parse_options.extensions),
        "put/3 should distribute extensions to parse options"
    ),
    PutParse = markdown_options:put(PutExtensions, parse, #{constructs => #{gfm_table => true}}),
    PutCompile = markdown_options:put(PutParse, compile, #{allow_dangerous_protocol => true}, #{extend => Gfm}),
    ?assertEqual(
        true,
        (((PutCompile#markdown_options.parse)#markdown_parse_options.constructs)#markdown_construct_options.gfm_table),
        "put/3 should cast parse overlays"
    ),
    ?assertEqual(
        true,
        (PutCompile#markdown_options.compile)#markdown_compile_options.allow_dangerous_protocol,
        "put/4 should cast compile overlays"
    ),
    ok.

-spec test_parse_options_casting_and_math_effects(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_parse_options_casting_and_math_effects(_Config) ->
    ?assertEqual(none, markdown_parse_options:cast_mdx_expression_parse(none)),
    ?assertEqual(none, markdown_parse_options:cast_mdx_esm_parse(none)),

    ExpressionParse = fun parse_mdx_expression/2,
    EsmParse = fun parse_mdx_esm/1,
    ?assertEqual(
        {some, ExpressionParse},
        markdown_parse_options:cast_mdx_expression_parse({some, ExpressionParse})
    ),
    ?assertEqual({some, EsmParse}, markdown_parse_options:cast_mdx_esm_parse({some, EsmParse})),

    Base = markdown_parse_options:gfm(),
    Overlay = markdown_parse_options:new(
        #{
            constructs => #{gfm_table => false, mdx_expression_text => true},
            mdx_expression_parse => {some, ExpressionParse},
            mdx_esm_parse => {some, EsmParse}
        },
        #{extend => Base}
    ),
    Constructs = Overlay#markdown_parse_options.constructs,
    ?assertEqual(true, Constructs#markdown_construct_options.gfm_strikethrough, "record extension should preserve GFM"),
    ?assertEqual(false, Constructs#markdown_construct_options.gfm_table, "construct overlays should update GFM"),
    ?assertEqual(true, Constructs#markdown_construct_options.mdx_expression_text, "construct overlays should add MDX"),
    ?assertEqual({some, ExpressionParse}, Overlay#markdown_parse_options.mdx_expression_parse),
    ?assertEqual({some, EsmParse}, Overlay#markdown_parse_options.mdx_esm_parse),
    ?assertEqual(Overlay, markdown_parse_options:new(Overlay), "records should pass through unchanged"),

    WithIal = markdown_parse_options:default(#{extensions => [markdown_ial]}),
    IalConstructs = WithIal#markdown_parse_options.constructs,
    ?assertEqual(true, IalConstructs#markdown_construct_options.attribute_list_flow),
    ?assertEqual(true, IalConstructs#markdown_construct_options.attribute_list_text),

    ?assertEqual(
        {ok, <<"<p>$foo$ <code class=\"language-math math-inline\">bar</code></p>"/utf8>>},
        markdown:to_html_with_options(
            <<"$foo$ $$bar$$"/utf8>>,
            markdown_options:default(#{
                parse => #{constructs => #{math_flow => true, math_text => true}, math_text_single_dollar => false}
            })
        ),
        "parse options should control single-dollar math through rendering"
    ),
    ok.

-spec test_top_level_cast_helpers_preserve_profile_context(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_top_level_cast_helpers_preserve_profile_context(_Config) ->
    ?assertEqual(
        true,
        (markdown_options:cast_compile(#{allow_dangerous_html => true}))#markdown_compile_options.allow_dangerous_html,
        "cast_compile/1 should accept castable compile maps"
    ),
    CastParse = markdown_options:cast_parse(#{math_text_single_dollar => false}),
    ?assertEqual(
        false,
        CastParse#markdown_parse_options.math_text_single_dollar,
        "cast_parse/1 should accept castable parse maps"
    ),

    Base = markdown_options:gfm(#{
        parse => #{gfm_strikethrough_single_tilde => false},
        compile => #{allow_dangerous_html => true}
    }),
    Compile = markdown_options:cast_compile([{allow_dangerous_protocol, true}], #{extend => Base}),
    ?assertEqual(true, Compile#markdown_compile_options.gfm_tagfilter, "cast_compile/2 should extend profile compile"),
    ?assertEqual(
        true,
        Compile#markdown_compile_options.allow_dangerous_html,
        "cast_compile/2 should preserve extended compile overlays"
    ),
    ?assertEqual(
        true,
        Compile#markdown_compile_options.allow_dangerous_protocol,
        "cast_compile/2 should apply new compile overlays"
    ),

    Parse = markdown_options:cast_parse(#{math_text_single_dollar => false}, #{extend => Base}),
    ?assertEqual(
        false,
        Parse#markdown_parse_options.gfm_strikethrough_single_tilde,
        "cast_parse/2 should preserve extended parse overlays"
    ),
    ?assertEqual(
        false,
        Parse#markdown_parse_options.math_text_single_dollar,
        "cast_parse/2 should apply new parse overlays"
    ),

    ?assertEqual(
        {ok, <<"<p>a ~b~ c</p>"/utf8>>},
        markdown:to_html_with_options(<<"a ~b~ c"/utf8>>, markdown_options:default()),
        "default options should leave GFM strikethrough literal"
    ),
    ?assertEqual(
        {ok, <<"<p>a <del>b</del> c</p>"/utf8>>},
        markdown:to_html_with_options(<<"a ~b~ c"/utf8>>, markdown_options:gfm()),
        "GFM options should enable GFM strikethrough"
    ),
    ?assertEqual(
        {ok, <<>>},
        markdown:to_html_with_options(<<"<A />\n">>, markdown_options:mdx()),
        "MDX options should parse JSX flow as a non-HTML node"
    ),
    ok.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec assert_contains(Haystack, Needle, Message) -> ok when
    Haystack :: binary(), Needle :: binary(), Message :: string().
assert_contains(Haystack, Needle, Message) ->
    ?assertMatch({_, _}, binary:match(Haystack, Needle), Message),
    ok.

%% @private
-spec enable_constructs(Keys, Constructs) -> Constructs when
    Keys :: [markdown_construct_options:key()], Constructs :: markdown_construct_options:t().
enable_constructs([Key | Keys], Constructs) ->
    enable_constructs(Keys, markdown_construct_options:put(Constructs, Key, true));
enable_constructs([], Constructs) ->
    Constructs.

%% @private
-spec parse_mdx_expression(Value, Kind) -> Signal when
    Value :: unicode:unicode_binary(),
    Kind :: markdown_mdx:expression_kind(),
    Signal :: markdown_mdx:signal().
parse_mdx_expression(_Value, _Kind) ->
    markdown_mdx_signal:ok().

%% @private
-spec parse_mdx_esm(Value) -> Signal when
    Value :: unicode:unicode_binary(), Signal :: markdown_mdx:signal().
parse_mdx_esm(_Value) ->
    markdown_mdx_signal:ok().
