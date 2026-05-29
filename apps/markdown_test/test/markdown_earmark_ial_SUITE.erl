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
-module(markdown_earmark_ial_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-23", modified => "2026-05-23"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_mdast.hrl").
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
    test_earmark_ial_blockquote_classes/1,
    test_earmark_ial_blockquote_mdast_attributes/1,
    test_earmark_ial_fenced_code_blockquote_heading_literal/1,
    test_earmark_ial_fenced_code_literal/1,
    test_earmark_ial_indented_code_attribute/1,
    test_earmark_ial_indented_code_mdast_attribute/1,
    test_earmark_ial_list_attributes/1,
    test_earmark_ial_list_mdast_attributes/1,
    test_earmark_block_ial_standalone_verbatim/1,
    test_earmark_block_ial_standalone_mdast_verbatim/1,
    test_earmark_block_ial_standalone_spaced_verbatim/1,
    test_earmark_block_ial_between_paragraphs/1,
    test_earmark_block_ial_after_blank_line/1,
    test_earmark_block_ial_indented_literal/1,
    test_earmark_block_ial_trailing_spaces/1,
    test_earmark_block_ial_consecutive_unassociated/1,
    test_earmark_block_ial_trailing_text_literal/1,
    test_earmark_block_ial_empty_literal/1,
    test_earmark_block_ial_without_colon_literal/1,
    test_earmark_block_ial_newline_before_data_literal/1,
    test_earmark_block_ial_multiline_data/1,
    test_earmark_block_ial_invalid_ignored/1,
    test_earmark_block_ial_partly_invalid_keeps_valid/1,
    test_earmark_ial_paragraph_classes/1,
    test_earmark_ial_paragraph_mdast_attributes/1,
    test_ial_mdast_wrapper_annotations/1,
    test_earmark_ial_setext_heading_classes/1,
    test_earmark_ial_setext_heading_mdast_attributes/1,
    test_earmark_inline_ial_blockquote_heading_no_space_class/1,
    test_earmark_inline_ial_heading_no_space_class/1,
    test_earmark_inline_ial_heading_no_space_disabled/1,
    test_earmark_inline_ial_heading_no_space_h6_class/1,
    test_earmark_inline_ial_heading_no_space_mdast_attributes/1,
    test_earmark_inline_ial_list_heading_no_space_attributes/1,
    test_earmark_span_ial_blockquote_heading_class/1,
    test_earmark_span_ial_blockquote_heading_disabled/1,
    test_earmark_span_ial_blockquote_heading_mdast_attributes/1,
    test_earmark_span_ial_blockquote_heading_ordinary/1,
    test_earmark_span_ial_link_class/1,
    test_earmark_span_ial_link_disabled/1,
    test_earmark_span_ial_link_mdast_attributes/1,
    test_earmark_span_ial_inline_code_class/1,
    test_earmark_span_ial_inline_code_disabled/1,
    test_earmark_span_ial_inline_code_mdast_attributes/1,
    test_earmark_span_ial_inline_code_newline_block_boundary/1,
    test_earmark_span_ial_inline_code_ordinary/1,
    test_earmark_span_ial_spaced_inline_code_class/1,
    test_earmark_span_ial_spaced_inline_code_disabled/1,
    test_earmark_span_ial_spaced_inline_code_mdast_attributes/1,
    test_earmark_span_ial_image_disabled/1,
    test_earmark_span_ial_image_id/1,
    test_earmark_span_ial_image_mdast_attributes/1,
    test_earmark_span_ial_image_ordinary/1,
    test_earmark_span_ial_image_reference_disabled/1,
    test_earmark_span_ial_image_reference_full_id/1,
    test_earmark_span_ial_image_reference_mdast_attributes/1,
    test_earmark_span_ial_image_reference_ordinary/1,
    test_earmark_span_ial_image_reference_shortcut_id/1,
    test_earmark_span_ial_spaced_image_attribute/1,
    test_earmark_span_ial_spaced_image_disabled/1,
    test_earmark_span_ial_spaced_image_mdast_attributes/1,
    test_earmark_span_ial_spaced_link_attribute/1,
    test_earmark_span_ial_spaced_link_disabled/1,
    test_earmark_span_ial_spaced_link_mdast_attributes/1,
    test_earmark_table_block_ial_attribute/1,
    test_earmark_table_block_ial_disabled/1,
    test_earmark_table_block_ial_mdast_attributes/1,
    test_earmark_table_span_ial_link_attribute/1,
    test_earmark_table_span_ial_link_disabled/1,
    test_earmark_table_span_ial_link_mdast_attributes/1,
    test_earmark_ial_thematic_break_classes/1,
    test_earmark_ial_thematic_break_mdast_attributes/1,
    test_kramdown_ial_fenced_code_classes/1,
    test_kramdown_ial_fenced_code_mdast_attributes/1,
    test_earmark_ial_missing_element_without_colon/1,
    test_kramdown_ial_heading_attributes/1,
    test_kramdown_ial_heading_mdast_attributes/1,
    test_kramdown_ial_paragraph_id/1,
    test_kramdown_ial_key_value_attribute/1
]).

%% Macros
-define(ial, markdown_options:default(#{parse => #{constructs => #{attribute_list_flow => true}}})).
-define(ial_parse, markdown_parse_options:default(#{constructs => #{attribute_list_flow => true}})).
-define(ial_span,
    markdown_options:default(#{
        parse => #{constructs => #{attribute_list_flow => true, attribute_list_text => true}}
    })
).
-define(ial_span_parse,
    markdown_parse_options:default(#{constructs => #{attribute_list_flow => true, attribute_list_text => true}})
).
-define(ial_gfm,
    markdown_options:gfm(#{
        parse => #{constructs => #{attribute_list_flow => true}}
    })
).
-define(ial_gfm_parse, markdown_parse_options:gfm(#{constructs => #{attribute_list_flow => true}})).
-define(ial_gfm_span,
    markdown_options:gfm(#{
        parse => #{constructs => #{attribute_list_flow => true, attribute_list_text => true}}
    })
).
-define(ial_gfm_span_parse,
    markdown_parse_options:gfm(#{constructs => #{attribute_list_flow => true, attribute_list_text => true}})
).

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec ial(Node, Attributes) -> Node when
    Node :: markdown_mdast_node:t(), Attributes :: markdown_ial:attributes().
ial(Node = #markdown_mdast_node{}, Attributes) ->
    markdown_ial:attributes_set(Node, Attributes).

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
            test_earmark_ial_blockquote_classes,
            test_earmark_ial_blockquote_mdast_attributes,
            test_earmark_ial_fenced_code_blockquote_heading_literal,
            test_earmark_ial_fenced_code_literal,
            test_earmark_ial_indented_code_attribute,
            test_earmark_ial_indented_code_mdast_attribute,
            test_earmark_ial_list_attributes,
            test_earmark_ial_list_mdast_attributes,
            test_earmark_block_ial_standalone_verbatim,
            test_earmark_block_ial_standalone_mdast_verbatim,
            test_earmark_block_ial_standalone_spaced_verbatim,
            test_earmark_block_ial_between_paragraphs,
            test_earmark_block_ial_after_blank_line,
            test_earmark_block_ial_indented_literal,
            test_earmark_block_ial_trailing_spaces,
            test_earmark_block_ial_consecutive_unassociated,
            test_earmark_block_ial_trailing_text_literal,
            test_earmark_block_ial_empty_literal,
            test_earmark_block_ial_without_colon_literal,
            test_earmark_block_ial_newline_before_data_literal,
            test_earmark_block_ial_multiline_data,
            test_earmark_block_ial_invalid_ignored,
            test_earmark_block_ial_partly_invalid_keeps_valid,
            test_earmark_ial_paragraph_classes,
            test_earmark_ial_paragraph_mdast_attributes,
            test_ial_mdast_wrapper_annotations,
            test_earmark_ial_setext_heading_classes,
            test_earmark_ial_setext_heading_mdast_attributes,
            test_earmark_inline_ial_blockquote_heading_no_space_class,
            test_earmark_inline_ial_heading_no_space_class,
            test_earmark_inline_ial_heading_no_space_disabled,
            test_earmark_inline_ial_heading_no_space_h6_class,
            test_earmark_inline_ial_heading_no_space_mdast_attributes,
            test_earmark_inline_ial_list_heading_no_space_attributes,
            test_earmark_span_ial_blockquote_heading_class,
            test_earmark_span_ial_blockquote_heading_disabled,
            test_earmark_span_ial_blockquote_heading_mdast_attributes,
            test_earmark_span_ial_blockquote_heading_ordinary,
            test_earmark_span_ial_link_class,
            test_earmark_span_ial_link_disabled,
            test_earmark_span_ial_link_mdast_attributes,
            test_earmark_span_ial_inline_code_class,
            test_earmark_span_ial_inline_code_disabled,
            test_earmark_span_ial_inline_code_mdast_attributes,
            test_earmark_span_ial_inline_code_newline_block_boundary,
            test_earmark_span_ial_inline_code_ordinary,
            test_earmark_span_ial_spaced_inline_code_class,
            test_earmark_span_ial_spaced_inline_code_disabled,
            test_earmark_span_ial_spaced_inline_code_mdast_attributes,
            test_earmark_span_ial_image_disabled,
            test_earmark_span_ial_image_id,
            test_earmark_span_ial_image_mdast_attributes,
            test_earmark_span_ial_image_ordinary,
            test_earmark_span_ial_image_reference_disabled,
            test_earmark_span_ial_image_reference_full_id,
            test_earmark_span_ial_image_reference_mdast_attributes,
            test_earmark_span_ial_image_reference_ordinary,
            test_earmark_span_ial_image_reference_shortcut_id,
            test_earmark_span_ial_spaced_image_attribute,
            test_earmark_span_ial_spaced_image_disabled,
            test_earmark_span_ial_spaced_image_mdast_attributes,
            test_earmark_span_ial_spaced_link_attribute,
            test_earmark_span_ial_spaced_link_disabled,
            test_earmark_span_ial_spaced_link_mdast_attributes,
            test_earmark_table_block_ial_attribute,
            test_earmark_table_block_ial_disabled,
            test_earmark_table_block_ial_mdast_attributes,
            test_earmark_table_span_ial_link_attribute,
            test_earmark_table_span_ial_link_disabled,
            test_earmark_table_span_ial_link_mdast_attributes,
            test_earmark_ial_thematic_break_classes,
            test_earmark_ial_thematic_break_mdast_attributes,
            test_kramdown_ial_fenced_code_classes,
            test_kramdown_ial_fenced_code_mdast_attributes,
            test_earmark_ial_missing_element_without_colon,
            test_kramdown_ial_heading_attributes,
            test_kramdown_ial_heading_mdast_attributes,
            test_kramdown_ial_paragraph_id,
            test_kramdown_ial_key_value_attribute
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

-spec test_earmark_ial_blockquote_classes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_ial_blockquote_classes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<blockquote class=\"class1 class2\">\n<p>bq with IAL</p>\n</blockquote>\n"/utf8>>},
        markdown:to_html_with_options(<<"> bq with IAL\n{:.class1 .class2}\n"/utf8>>, ?ial),
        "should apply block IAL classes to the previous blockquote"
    ).

-spec test_earmark_ial_blockquote_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_ial_blockquote_mdast_attributes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    ial(
                        markdown_mdast_node:blockquote(#markdown_mdast_blockquote{
                            children = ?'vec!'([
                                markdown_mdast_node:paragraph(#markdown_mdast_paragraph{
                                    children = ?'vec!'([
                                        markdown_mdast_node:text(#markdown_mdast_text{
                                            value = <<"bq with IAL">>,
                                            position = {some, markdown_unist_position:new(1, 3, 2, 1, 14, 13)}
                                        })
                                    ]),
                                    position = {some, markdown_unist_position:new(1, 3, 2, 1, 14, 13)}
                                })
                            ]),
                            position = {some, markdown_unist_position:new(1, 1, 0, 1, 14, 13)}
                        }),
                        ?'vec!'([
                            markdown_mdast_attribute:new(<<"class">>, <<"class1 class2">>)
                        ])
                    )
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 3, 1, 33)}
            })},
        markdown:to_mdast(<<"> bq with IAL\n{:.class1 .class2}\n"/utf8>>, ?ial_parse),
        "should apply block IAL classes to blockquote mdast"
    ).

-spec test_earmark_ial_fenced_code_blockquote_heading_literal(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_ial_fenced_code_blockquote_heading_literal(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<pre><code>&gt; ## hello {: .example}\n</code></pre>\n"/utf8>>},
        markdown:to_html_with_options(<<"```\n> ## hello {: .example}\n```\n"/utf8>>, ?ial),
        "should leave IAL-looking text inside fenced code literal"
    ).

-spec test_earmark_ial_fenced_code_literal(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_ial_fenced_code_literal(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<pre><code>hello {: .example}\n</code></pre>\n"/utf8>>},
        markdown:to_html_with_options(<<"```\nhello {: .example}\n```\n"/utf8>>, ?ial),
        "should leave IAL-looking text inside fenced code literal"
    ).

-spec test_earmark_ial_indented_code_attribute(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_ial_indented_code_attribute(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/indented_code_blocks_test.exs
    ?assertMatch(
        {ok, <<"<pre lang=\"de:at\"><code>wunderbar\n</code></pre>\n"/utf8>>},
        markdown:to_html_with_options(<<"    wunderbar\n{: lang=\"de:at\"}\n"/utf8>>, ?ial),
        "should apply a following block IAL attribute to indented code"
    ).

-spec test_earmark_ial_indented_code_mdast_attribute(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_ial_indented_code_mdast_attribute(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/indented_code_blocks_test.exs
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    ial(
                        markdown_mdast_node:code(#markdown_mdast_code{
                            value = <<"hello">>,
                            position = {some, markdown_unist_position:new(1, 1, 0, 1, 10, 9)},
                            lang = none,
                            meta = none
                        }),
                        ?'vec!'([
                            markdown_mdast_attribute:new(<<"lang">>, <<"de:at">>)
                        ])
                    )
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 3, 1, 27)}
            })},
        markdown:to_mdast(<<"    hello\n{: lang=\"de:at\"}\n"/utf8>>, ?ial_parse),
        "should apply a following block IAL attribute to indented code mdast"
    ).

-spec test_earmark_ial_list_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_ial_list_attributes(_Config) ->
    ?assertMatch(
        {ok, <<"<ul class=\"class1 class2\">\n<li>li with IAL</li>\n</ul>\n"/utf8>>},
        markdown:to_html_with_options(<<"- li with IAL\n{:.class1 .class2}\n"/utf8>>, ?ial),
        "should apply block IAL classes to the previous list"
    ),
    ?assertMatch(
        {ok, <<"<ol style=\"list-style: lower-latin\">\n<li>one</li>\n<li>two</li>\n</ol>\n"/utf8>>},
        markdown:to_html_with_options(<<"1. one\n2. two\n{:style=\"list-style: lower-latin\"}\n"/utf8>>, ?ial),
        "should apply style block IALs to the previous ordered list"
    ).

-spec test_earmark_ial_list_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_ial_list_mdast_attributes(_Config) ->
    {ok, #markdown_mdast_node{inner = #markdown_mdast_root{children = Children}}} =
        markdown:to_mdast(<<"1. one\n2. two\n{:style=\"list-style: lower-latin\"}\n"/utf8>>, ?ial_parse),
    List = markdown_vec:get(Children, 0),
    ?assertEqual(
        ?'vec!'([markdown_mdast_attribute:new(<<"style">>, <<"list-style: lower-latin">>)]),
        markdown_ial:attributes(List),
        "should apply style block IALs to list mdast"
    ).

-spec test_earmark_block_ial_standalone_verbatim(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_block_ial_standalone_verbatim(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/block_ial_test.exs
    ?assertMatch(
        {ok, <<"<p>{:hello=world}</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"{:hello=world}\n"/utf8>>, ?ial),
        "should render an unassociated block IAL as verbatim paragraph text"
    ).

-spec test_earmark_block_ial_standalone_mdast_verbatim(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_block_ial_standalone_mdast_verbatim(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/block_ial_test.exs
    {ok, #markdown_mdast_node{inner = #markdown_mdast_root{children = Children}}} =
        markdown:to_mdast(<<"{:hello=world}\n"/utf8>>, ?ial_parse),
    Paragraph =
        #markdown_mdast_node{inner = #markdown_mdast_paragraph{children = ParagraphChildren}} =
        markdown_vec:get(Children, 0),
    #markdown_mdast_node{inner = #markdown_mdast_text{value = <<"{:hello=world}">>}} =
        markdown_vec:get(ParagraphChildren, 0),
    ?assertEqual(
        markdown_vec:new(),
        markdown_ial:attributes(Paragraph),
        "should not annotate an unassociated block IAL paragraph"
    ).

-spec test_earmark_block_ial_standalone_spaced_verbatim(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_block_ial_standalone_spaced_verbatim(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/block_ial_test.exs
    ?assertMatch(
        {ok, <<"<p>{: hello=world  }</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"{: hello=world  }\n"/utf8>>, ?ial),
        "should render a spaced unassociated block IAL as verbatim paragraph text"
    ).

-spec test_earmark_block_ial_between_paragraphs(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_block_ial_between_paragraphs(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/block_ial_test.exs
    ?assertMatch(
        {ok, <<"<p hello=\"world\">Before</p>\n<p>After</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"Before\n{:hello=world}\nAfter\n"/utf8>>, ?ial),
        "should associate a block IAL only with the preceding paragraph"
    ).

-spec test_earmark_block_ial_after_blank_line(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_block_ial_after_blank_line(_Config) ->
    ?assertMatch(
        {ok, <<"<p hello=\"world\">Before</p>\n<p>After</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"Before\n\n{:hello=world}\nAfter\n"/utf8>>, ?ial),
        "should associate a block IAL with the previous block across blank lines"
    ).

-spec test_earmark_block_ial_indented_literal(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_block_ial_indented_literal(_Config) ->
    %% Source: https://kramdown.gettalong.org/syntax.html#block-ials
    ?assertMatch(
        {ok, <<"<p>Before\n{: #id .class}</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"Before\n  {: #id .class}\n"/utf8>>, ?ial),
        "should keep an indented IAL-looking line inside the paragraph"
    ),
    NoIndentedCode = markdown_options:default(#{
        parse => #{constructs => #{attribute_list_flow => true, code_indented => false}}
    }),
    ?assertMatch(
        {ok, <<"<p>Before\n{: #id}</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"Before\n    {: #id}\n"/utf8>>, NoIndentedCode),
        "should keep a deeply indented IAL-looking line literal when indented code is disabled"
    ).

-spec test_earmark_block_ial_trailing_spaces(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_block_ial_trailing_spaces(_Config) ->
    %% Source: https://kramdown.gettalong.org/syntax.html#block-ials
    Markdown = <<"Before\n{: #id .class}   \n"/utf8>>,
    ?assertMatch(
        {ok, <<"<p id=\"id\" class=\"class\">Before</p>\n"/utf8>>},
        markdown:to_html_with_options(Markdown, ?ial),
        "should allow trailing whitespace after a block IAL"
    ),
    ?assertMatch(
        {ok, <<"<p>Before\n{: #id .class}</p>\n"/utf8>>},
        markdown:to_html(Markdown),
        "should leave the same line literal when block IALs are disabled"
    ).

-spec test_earmark_block_ial_consecutive_unassociated(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_block_ial_consecutive_unassociated(_Config) ->
    %% Source: https://kramdown.gettalong.org/syntax.html#block-ials
    ?assertMatch(
        {ok, <<"<p id=\"one\">Before</p>\n<p>{: #two}\nAfter</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"Before\n{: #one}\n{: #two}\nAfter\n"/utf8>>, ?ial),
        "should not associate a second consecutive block IAL"
    ).

-spec test_earmark_block_ial_trailing_text_literal(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_block_ial_trailing_text_literal(_Config) ->
    %% Source: https://kramdown.gettalong.org/syntax.html#block-ials
    ?assertMatch(
        {ok, <<"<p>Before\n{: #one} trailing</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"Before\n{: #one} trailing\n"/utf8>>, ?ial),
        "should reject a block IAL followed by non-whitespace trailing text"
    ).

-spec test_earmark_block_ial_empty_literal(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_block_ial_empty_literal(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/block_ial_test.exs
    ?assertMatch(
        {ok, <<"<p>Before\n{}</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"Before\n{}\n"/utf8>>, ?ial),
        "should keep an empty block IAL-looking line literal"
    ).

-spec test_earmark_block_ial_without_colon_literal(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_block_ial_without_colon_literal(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/block_ial_test.exs
    ?assertMatch(
        {ok, <<"<p>Before\n{#id}</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"Before\n{#id}\n"/utf8>>, ?ial),
        "should keep a block IAL-looking line without a colon literal"
    ).

-spec test_earmark_block_ial_newline_before_data_literal(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_block_ial_newline_before_data_literal(_Config) ->
    %% Source: https://kramdown.gettalong.org/syntax.html#block-ials
    ?assertMatch(
        {ok, <<"<p>Before\n{\n: #id}</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"Before\n{\n: #id}\n"/utf8>>, ?ial),
        "should keep a block IAL-looking list literal when data starts on the next line"
    ).

-spec test_earmark_block_ial_multiline_data(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_block_ial_multiline_data(_Config) ->
    %% Source: https://kramdown.gettalong.org/syntax.html#block-ials
    ?assertMatch(
        {ok, <<"<p id=\"id\" class=\"class\">Before</p>\n\n"/utf8>>},
        markdown:to_html_with_options(<<"Before\n{: #id\n .class}\n"/utf8>>, ?ial),
        "should continue block IAL data across a line ending"
    ).

-spec test_earmark_block_ial_invalid_ignored(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_block_ial_invalid_ignored(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/block_ial_test.exs
    ?assertMatch(
        {ok, <<"<p>Before</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"Before\n{:hello}\n"/utf8>>, ?ial),
        "should ignore illegal block IAL tokens without changing the paragraph"
    ).

-spec test_earmark_block_ial_partly_invalid_keeps_valid(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_block_ial_partly_invalid_keeps_valid(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/block_ial_test.exs
    ?assertMatch(
        {ok, <<"<p title=\"world\">Before</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"Before\n{:hello title=world}\n"/utf8>>, ?ial),
        "should ignore illegal block IAL tokens while keeping valid attributes"
    ).

-spec test_earmark_ial_paragraph_classes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_ial_paragraph_classes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<p class=\"class1 class2\">text with IAL</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"text with IAL\n{:.class1 .class2}\n"/utf8>>, ?ial),
        "should apply block IAL classes to the previous paragraph"
    ).

-spec test_earmark_ial_paragraph_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_ial_paragraph_mdast_attributes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    ial(
                        markdown_mdast_node:paragraph(#markdown_mdast_paragraph{
                            children = ?'vec!'([
                                markdown_mdast_node:text(#markdown_mdast_text{
                                    value = <<"text with IAL">>,
                                    position = {some, markdown_unist_position:new(1, 1, 0, 1, 14, 13)}
                                })
                            ]),
                            position = {some, markdown_unist_position:new(1, 1, 0, 1, 14, 13)}
                        }),
                        ?'vec!'([
                            markdown_mdast_attribute:new(<<"class">>, <<"class1 class2">>)
                        ])
                    )
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 3, 1, 33)}
            })},
        markdown:to_mdast(<<"text with IAL\n{:.class1 .class2}\n"/utf8>>, ?ial_parse),
        "should apply block IAL classes to paragraph mdast"
    ).

-spec test_ial_mdast_wrapper_annotations(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_ial_mdast_wrapper_annotations(_Config) ->
    {ok, #markdown_mdast_node{inner = #markdown_mdast_root{children = Children}}} =
        markdown:to_mdast(<<"text with IAL\n{:.class1 .class2}\n"/utf8>>, ?ial_parse),
    Paragraph = markdown_vec:get(Children, 0),
    Attributes = ?'vec!'([
        markdown_mdast_attribute:new(<<"class">>, <<"class1 class2">>)
    ]),
    ?assertEqual(Attributes, markdown_ial:attributes(Paragraph), "should expose IAL data through wrapper helper"),
    ?assertEqual(
        {some, Attributes},
        markdown_mdast_node:annotation_get(Paragraph, markdown_ial),
        "should store IAL data under the markdown_ial annotation key"
    ).

-spec test_earmark_ial_setext_heading_classes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_ial_setext_heading_classes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<h1 class=\"alpha beta\">Headline</h1>\n"/utf8>>},
        markdown:to_html_with_options(<<"Headline\n=========\n{:.alpha .beta}\n"/utf8>>, ?ial),
        "should apply block IAL classes to the previous setext heading"
    ).

-spec test_earmark_ial_setext_heading_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_ial_setext_heading_mdast_attributes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    ial(
                        markdown_mdast_node:heading(#markdown_mdast_heading{
                            depth = 1,
                            children = ?'vec!'([
                                markdown_mdast_node:text(#markdown_mdast_text{
                                    value = <<"Headline">>,
                                    position = {some, markdown_unist_position:new(1, 1, 0, 1, 9, 8)}
                                })
                            ]),
                            position = {some, markdown_unist_position:new(1, 1, 0, 2, 10, 18)}
                        }),
                        ?'vec!'([
                            markdown_mdast_attribute:new(<<"class">>, <<"alpha beta">>)
                        ])
                    )
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 4, 1, 35)}
            })},
        markdown:to_mdast(<<"Headline\n=========\n{:.alpha .beta}\n"/utf8>>, ?ial_parse),
        "should apply block IAL classes to setext heading mdast"
    ).

-spec test_earmark_inline_ial_heading_no_space_class(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_inline_ial_heading_no_space_class(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/inline_ial_test.exs
    ?assertMatch(
        {ok, <<"<h1 class=\"classy\">A Header</h1>\n"/utf8>>},
        markdown:to_html_with_options(<<"# A Header{:.classy}\n"/utf8>>, ?ial_span),
        "should apply a no-space inline IAL class to an h1 heading"
    ).

-spec test_earmark_inline_ial_heading_no_space_h6_class(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_inline_ial_heading_no_space_h6_class(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/inline_ial_test.exs
    ?assertMatch(
        {ok, <<"<h6 class=\"classy\">Another Header</h6>\n"/utf8>>},
        markdown:to_html_with_options(<<"###### Another Header{:.classy}\n"/utf8>>, ?ial_span),
        "should apply a no-space inline IAL class to an h6 heading"
    ).

-spec test_earmark_inline_ial_blockquote_heading_no_space_class(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_inline_ial_blockquote_heading_no_space_class(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/inline_ial_test.exs
    ?assertMatch(
        {ok, <<"<blockquote>\n<h1 class=\"classy-again\">Bq Header</h1>\n</blockquote>\n"/utf8>>},
        markdown:to_html_with_options(<<"> # Bq Header{:.classy-again}\n"/utf8>>, ?ial_span),
        "should apply a no-space inline IAL class to a blockquote heading"
    ).

-spec test_earmark_inline_ial_list_heading_no_space_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_inline_ial_list_heading_no_space_attributes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/inline_ial_test.exs
    ?assertMatch(
        {ok, <<"<ul>\n<li>\n<h1 class=\"class42\" title=\"xxx\">Bq in a list</h1>\n</li>\n</ul>\n"/utf8>>},
        markdown:to_html_with_options(<<"- # Bq in a list{:.class42 title=xxx}\n"/utf8>>, ?ial_span),
        "should apply no-space inline IAL attributes to a list-contained heading"
    ).

-spec test_earmark_inline_ial_heading_no_space_disabled(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_inline_ial_heading_no_space_disabled(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/inline_ial_test.exs
    ?assertMatch(
        {ok, <<"<h1>A Header{:.classy}</h1>\n"/utf8>>},
        markdown:to_html_with_options(<<"# A Header{:.classy}\n"/utf8>>, ?ial),
        "should leave no-space heading IAL text literal when attribute_list_text is disabled"
    ).

-spec test_earmark_inline_ial_heading_no_space_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_inline_ial_heading_no_space_mdast_attributes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/inline_ial_test.exs
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    ial(
                        markdown_mdast_node:heading(#markdown_mdast_heading{
                            depth = 1,
                            children = ?'vec!'([
                                markdown_mdast_node:text(#markdown_mdast_text{
                                    value = <<"A Header">>,
                                    position = {some, markdown_unist_position:new(1, 3, 2, 1, 11, 10)}
                                })
                            ]),
                            position = {some, markdown_unist_position:new(1, 1, 0, 1, 21, 20)}
                        }),
                        ?'vec!'([
                            markdown_mdast_attribute:new(<<"class">>, <<"classy">>)
                        ])
                    )
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 2, 1, 21)}
            })},
        markdown:to_mdast(<<"# A Header{:.classy}\n"/utf8>>, ?ial_span_parse),
        "should apply no-space inline IAL attributes to heading mdast"
    ).

-spec test_earmark_span_ial_blockquote_heading_class(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_blockquote_heading_class(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<blockquote>\n<h3 class=\"classy\">some code</h3>\n</blockquote>\n"/utf8>>},
        markdown:to_html_with_options(<<"> ### some code {: .classy}\n"/utf8>>, ?ial_span),
        "should apply a same-line span IAL class to a blockquote heading"
    ).

-spec test_earmark_span_ial_blockquote_heading_disabled(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_blockquote_heading_disabled(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<blockquote>\n<h3>some code {: .classy}</h3>\n</blockquote>\n"/utf8>>},
        markdown:to_html_with_options(<<"> ### some code {: .classy}\n"/utf8>>, ?ial),
        "should leave heading IAL text literal when attribute_list_text is disabled"
    ).

-spec test_earmark_span_ial_blockquote_heading_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_blockquote_heading_mdast_attributes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    markdown_mdast_node:blockquote(#markdown_mdast_blockquote{
                        children = ?'vec!'([
                            ial(
                                markdown_mdast_node:heading(#markdown_mdast_heading{
                                    depth = 3,
                                    children = ?'vec!'([
                                        markdown_mdast_node:text(#markdown_mdast_text{
                                            value = <<"some code">>,
                                            position = {some, markdown_unist_position:new(1, 7, 6, 1, 16, 15)}
                                        })
                                    ]),
                                    position = {some, markdown_unist_position:new(1, 3, 2, 1, 28, 27)}
                                }),
                                ?'vec!'([
                                    markdown_mdast_attribute:new(<<"class">>, <<"classy">>)
                                ])
                            )
                        ]),
                        position = {some, markdown_unist_position:new(1, 1, 0, 1, 28, 27)}
                    })
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 2, 1, 28)}
            })},
        markdown:to_mdast(<<"> ### some code {: .classy}\n"/utf8>>, ?ial_span_parse),
        "should apply a same-line span IAL class to blockquote heading mdast"
    ).

-spec test_earmark_span_ial_blockquote_heading_ordinary(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_blockquote_heading_ordinary(_Config) ->
    ?assertMatch(
        {ok, <<"<blockquote>\n<h3>some code</h3>\n</blockquote>\n"/utf8>>},
        markdown:to_html_with_options(<<"> ### some code\n"/utf8>>, ?ial_span),
        "should preserve ordinary blockquote heading output"
    ).

-spec test_earmark_span_ial_link_class(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_link_class(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<p><a href=\"url\" class=\"classy\">link</a></p>\n"/utf8>>},
        markdown:to_html_with_options(<<"[link](url){: .classy}\n"/utf8>>, ?ial_span),
        "should apply a direct span IAL class to a link"
    ).

-spec test_earmark_span_ial_link_disabled(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_link_disabled(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<p><a href=\"url\">link</a>{: .classy}</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"[link](url){: .classy}\n"/utf8>>, ?ial),
        "should leave span IAL text literal when attribute_list_text is disabled"
    ).

-spec test_earmark_span_ial_link_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_link_mdast_attributes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    markdown_mdast_node:paragraph(#markdown_mdast_paragraph{
                        children = ?'vec!'([
                            ial(
                                markdown_mdast_node:link(#markdown_mdast_link{
                                    children = ?'vec!'([
                                        markdown_mdast_node:text(#markdown_mdast_text{
                                            value = <<"link">>,
                                            position = {some, markdown_unist_position:new(1, 2, 1, 1, 6, 5)}
                                        })
                                    ]),
                                    position = {some, markdown_unist_position:new(1, 1, 0, 1, 12, 11)},
                                    url = <<"url">>,
                                    title = none
                                }),
                                ?'vec!'([
                                    markdown_mdast_attribute:new(<<"class">>, <<"classy">>)
                                ])
                            )
                        ]),
                        position = {some, markdown_unist_position:new(1, 1, 0, 1, 23, 22)}
                    })
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 2, 1, 23)}
            })},
        markdown:to_mdast(<<"[link](url){: .classy}\n"/utf8>>, ?ial_span_parse),
        "should apply a direct span IAL class to link mdast"
    ).

-spec test_earmark_span_ial_inline_code_class(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_inline_code_class(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<p><code class=\"classy\">some code</code></p>\n"/utf8>>},
        markdown:to_html_with_options(<<96, "some code", 96, "{: .classy}\n">>, ?ial_span),
        "should apply a direct span IAL class to inline code"
    ).

-spec test_earmark_span_ial_inline_code_disabled(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_inline_code_disabled(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<p><code>some code</code>{: .classy}</p>\n"/utf8>>},
        markdown:to_html_with_options(<<96, "some code", 96, "{: .classy}\n">>, ?ial),
        "should leave inline-code IAL text literal when attribute_list_text is disabled"
    ).

-spec test_earmark_span_ial_inline_code_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_inline_code_mdast_attributes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    markdown_mdast_node:paragraph(#markdown_mdast_paragraph{
                        children = ?'vec!'([
                            ial(
                                markdown_mdast_node:inline_code(#markdown_mdast_inline_code{
                                    value = <<"some code">>,
                                    position = {some, markdown_unist_position:new(1, 1, 0, 1, 12, 11)}
                                }),
                                ?'vec!'([
                                    markdown_mdast_attribute:new(<<"class">>, <<"classy">>)
                                ])
                            )
                        ]),
                        position = {some, markdown_unist_position:new(1, 1, 0, 1, 23, 22)}
                    })
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 2, 1, 23)}
            })},
        markdown:to_mdast(<<96, "some code", 96, "{: .classy}\n">>, ?ial_span_parse),
        "should apply a direct span IAL class to inline-code mdast"
    ).

-spec test_earmark_span_ial_inline_code_newline_block_boundary(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_inline_code_newline_block_boundary(_Config) ->
    ?assertMatch(
        {ok, <<"<p class=\"classy\"><code>some code</code></p>\n"/utf8>>},
        markdown:to_html_with_options(<<96, "some code", 96, "\n{: .classy}\n">>, ?ial_span),
        "should treat a following-line inline-code IAL as a paragraph block IAL"
    ).

-spec test_earmark_span_ial_inline_code_ordinary(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_inline_code_ordinary(_Config) ->
    ?assertMatch(
        {ok, <<"<p><code>some code</code></p>\n"/utf8>>},
        markdown:to_html_with_options(<<96, "some code", 96, "\n">>, ?ial_span),
        "should not add a default inline class to ordinary inline code"
    ).

-spec test_earmark_span_ial_spaced_inline_code_class(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_spaced_inline_code_class(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    %% Symmetry case from Earmark's direct inline-code and spaced-link IAL examples.
    ?assertMatch(
        {ok, <<"<p><code class=\"classy\">some code</code></p>\n"/utf8>>},
        markdown:to_html_with_options(<<96, "some code", 96, " {: .classy}\n">>, ?ial_span),
        "should apply a spaced span IAL class to inline code"
    ).

-spec test_earmark_span_ial_spaced_inline_code_disabled(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_spaced_inline_code_disabled(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    %% Symmetry case from Earmark's direct inline-code and spaced-link IAL examples.
    ?assertMatch(
        {ok, <<"<p><code>some code</code> {: .classy}</p>\n"/utf8>>},
        markdown:to_html_with_options(<<96, "some code", 96, " {: .classy}\n">>, ?ial),
        "should leave spaced inline-code IAL text literal when attribute_list_text is disabled"
    ).

-spec test_earmark_span_ial_spaced_inline_code_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_spaced_inline_code_mdast_attributes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    %% Symmetry case from Earmark's direct inline-code and spaced-link IAL examples.
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    markdown_mdast_node:paragraph(#markdown_mdast_paragraph{
                        children = ?'vec!'([
                            ial(
                                markdown_mdast_node:inline_code(#markdown_mdast_inline_code{
                                    value = <<"some code">>,
                                    position = {some, markdown_unist_position:new(1, 1, 0, 1, 12, 11)}
                                }),
                                ?'vec!'([
                                    markdown_mdast_attribute:new(<<"class">>, <<"classy">>)
                                ])
                            )
                        ]),
                        position = {some, markdown_unist_position:new(1, 1, 0, 1, 24, 23)}
                    })
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 2, 1, 24)}
            })},
        markdown:to_mdast(<<96, "some code", 96, " {: .classy}\n">>, ?ial_span_parse),
        "should apply a spaced span IAL class to inline-code mdast"
    ).

-spec test_earmark_span_ial_image_disabled(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_image_disabled(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<p><img src=\"url\" alt=\"link\" />{:#thatsme}</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"![link](url){:#thatsme}\n"/utf8>>, ?ial),
        "should leave image IAL text literal when attribute_list_text is disabled"
    ).

-spec test_earmark_span_ial_image_id(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_image_id(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<p><img src=\"url\" alt=\"link\" id=\"thatsme\" /></p>\n"/utf8>>},
        markdown:to_html_with_options(<<"![link](url){:#thatsme}\n"/utf8>>, ?ial_span),
        "should apply a direct span IAL id to an image"
    ).

-spec test_earmark_span_ial_image_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_image_mdast_attributes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    markdown_mdast_node:paragraph(#markdown_mdast_paragraph{
                        children = ?'vec!'([
                            ial(
                                markdown_mdast_node:image(#markdown_mdast_image{
                                    position = {some, markdown_unist_position:new(1, 1, 0, 1, 13, 12)},
                                    alt = <<"link">>,
                                    url = <<"url">>,
                                    title = none
                                }),
                                ?'vec!'([
                                    markdown_mdast_attribute:new(<<"id">>, <<"thatsme">>)
                                ])
                            )
                        ]),
                        position = {some, markdown_unist_position:new(1, 1, 0, 1, 24, 23)}
                    })
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 2, 1, 24)}
            })},
        markdown:to_mdast(<<"![link](url){:#thatsme}\n"/utf8>>, ?ial_span_parse),
        "should apply a direct span IAL id to image mdast"
    ).

-spec test_earmark_span_ial_image_ordinary(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_image_ordinary(_Config) ->
    ?assertMatch(
        {ok, <<"<p><img src=\"url\" alt=\"link\" /></p>\n"/utf8>>},
        markdown:to_html_with_options(<<"![link](url)\n"/utf8>>, ?ial_span),
        "should preserve ordinary image attribute order"
    ).

-spec test_earmark_span_ial_image_reference_disabled(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_image_reference_disabled(_Config) ->
    %% Sources:
    %% - https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    %% - https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/links_images/img_test.exs
    ?assertMatch(
        {ok, <<"<p><img src=\"/url\" alt=\"foo\" title=\"title\" />{:#thatsme}</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"[foo]: /url \"title\"\n\n![foo]{:#thatsme}\n"/utf8>>, ?ial),
        "should leave image-reference IAL text literal when attribute_list_text is disabled"
    ).

-spec test_earmark_span_ial_image_reference_full_id(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_image_reference_full_id(_Config) ->
    %% Sources:
    %% - https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    %% - https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/links_images/img_test.exs
    ?assertMatch(
        {ok, <<"<p><img src=\"/url\" alt=\"foo\" title=\"title\" id=\"thatsme\" /></p>\n"/utf8>>},
        markdown:to_html_with_options(<<"![foo][bar]{:#thatsme}\n\n[bar]: /url \"title\"\n"/utf8>>, ?ial_span),
        "should apply a direct span IAL id to a full image reference"
    ).

-spec test_earmark_span_ial_image_reference_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_image_reference_mdast_attributes(_Config) ->
    %% Sources:
    %% - https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    %% - https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/links_images/img_test.exs
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    markdown_mdast_node:definition(#markdown_mdast_definition{
                        position = {some, markdown_unist_position:new(1, 1, 0, 1, 20, 19)},
                        url = <<"/url">>,
                        title = {some, <<"title">>},
                        identifier = <<"foo">>,
                        label = {some, <<"foo">>}
                    }),
                    markdown_mdast_node:paragraph(#markdown_mdast_paragraph{
                        children = ?'vec!'([
                            ial(
                                markdown_mdast_node:image_reference(#markdown_mdast_image_reference{
                                    position = {some, markdown_unist_position:new(3, 1, 21, 3, 7, 27)},
                                    alt = <<"foo">>,
                                    reference_kind = shortcut,
                                    identifier = <<"foo">>,
                                    label = {some, <<"foo">>}
                                }),
                                ?'vec!'([
                                    markdown_mdast_attribute:new(<<"id">>, <<"thatsme">>)
                                ])
                            )
                        ]),
                        position = {some, markdown_unist_position:new(3, 1, 21, 3, 18, 38)}
                    })
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 4, 1, 39)}
            })},
        markdown:to_mdast(<<"[foo]: /url \"title\"\n\n![foo]{:#thatsme}\n"/utf8>>, ?ial_span_parse),
        "should apply a direct span IAL id to image-reference mdast"
    ).

-spec test_earmark_span_ial_image_reference_ordinary(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_image_reference_ordinary(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/links_images/img_test.exs
    ?assertMatch(
        {ok, <<"<p><img src=\"/url\" alt=\"foo\" title=\"title\" /></p>\n"/utf8>>},
        markdown:to_html_with_options(<<"[foo]: /url \"title\"\n\n![foo]\n"/utf8>>, ?ial_span),
        "should preserve ordinary image-reference output"
    ).

-spec test_earmark_span_ial_image_reference_shortcut_id(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_image_reference_shortcut_id(_Config) ->
    %% Sources:
    %% - https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    %% - https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/links_images/img_test.exs
    ?assertMatch(
        {ok, <<"<p><img src=\"/url\" alt=\"foo\" title=\"title\" id=\"thatsme\" /></p>\n"/utf8>>},
        markdown:to_html_with_options(<<"[foo]: /url \"title\"\n\n![foo]{:#thatsme}\n"/utf8>>, ?ial_span),
        "should apply a direct span IAL id to a shortcut image reference"
    ).

-spec test_earmark_span_ial_spaced_image_attribute(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_spaced_image_attribute(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    %% Symmetry case from Earmark's direct-image and spaced-link IAL examples.
    ?assertMatch(
        {ok, <<"<p><img src=\"url\" alt=\"link\" lang=\"fr\" /></p>\n"/utf8>>},
        markdown:to_html_with_options(<<"![link](url) {:lang=fr}\n"/utf8>>, ?ial_span),
        "should apply a spaced span IAL attribute to an image"
    ).

-spec test_earmark_span_ial_spaced_image_disabled(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_spaced_image_disabled(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    %% Symmetry case from Earmark's direct-image and spaced-link IAL examples.
    ?assertMatch(
        {ok, <<"<p><img src=\"url\" alt=\"link\" /> {:lang=fr}</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"![link](url) {:lang=fr}\n"/utf8>>, ?ial),
        "should leave spaced image IAL text literal when attribute_list_text is disabled"
    ).

-spec test_earmark_span_ial_spaced_image_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_spaced_image_mdast_attributes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    %% Symmetry case from Earmark's direct-image and spaced-link IAL examples.
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    markdown_mdast_node:paragraph(#markdown_mdast_paragraph{
                        children = ?'vec!'([
                            ial(
                                markdown_mdast_node:image(#markdown_mdast_image{
                                    position = {some, markdown_unist_position:new(1, 1, 0, 1, 13, 12)},
                                    alt = <<"link">>,
                                    url = <<"url">>,
                                    title = none
                                }),
                                ?'vec!'([
                                    markdown_mdast_attribute:new(<<"lang">>, <<"fr">>)
                                ])
                            )
                        ]),
                        position = {some, markdown_unist_position:new(1, 1, 0, 1, 24, 23)}
                    })
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 2, 1, 24)}
            })},
        markdown:to_mdast(<<"![link](url) {:lang=fr}\n"/utf8>>, ?ial_span_parse),
        "should apply a spaced span IAL attribute to image mdast"
    ).

-spec test_earmark_span_ial_spaced_link_attribute(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_spaced_link_attribute(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<p><a href=\"url\" lang=\"fr\">link</a></p>\n"/utf8>>},
        markdown:to_html_with_options(<<"[link](url) {:lang=fr}\n"/utf8>>, ?ial_span),
        "should apply a spaced span IAL attribute to a link"
    ).

-spec test_earmark_span_ial_spaced_link_disabled(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_spaced_link_disabled(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<p><a href=\"url\">link</a> {:lang=fr}</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"[link](url) {:lang=fr}\n"/utf8>>, ?ial),
        "should leave spaced span IAL text literal when attribute_list_text is disabled"
    ).

-spec test_earmark_span_ial_spaced_link_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_span_ial_spaced_link_mdast_attributes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    markdown_mdast_node:paragraph(#markdown_mdast_paragraph{
                        children = ?'vec!'([
                            ial(
                                markdown_mdast_node:link(#markdown_mdast_link{
                                    children = ?'vec!'([
                                        markdown_mdast_node:text(#markdown_mdast_text{
                                            value = <<"link">>,
                                            position = {some, markdown_unist_position:new(1, 2, 1, 1, 6, 5)}
                                        })
                                    ]),
                                    position = {some, markdown_unist_position:new(1, 1, 0, 1, 12, 11)},
                                    url = <<"url">>,
                                    title = none
                                }),
                                ?'vec!'([
                                    markdown_mdast_attribute:new(<<"lang">>, <<"fr">>)
                                ])
                            )
                        ]),
                        position = {some, markdown_unist_position:new(1, 1, 0, 1, 23, 22)}
                    })
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 2, 1, 23)}
            })},
        markdown:to_mdast(<<"[link](url) {:lang=fr}\n"/utf8>>, ?ial_span_parse),
        "should apply a spaced span IAL attribute to link mdast"
    ).

-spec test_earmark_table_block_ial_attribute(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_table_block_ial_attribute(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/table_test.exs
    %% This project follows GFM table syntax, so the source sample is shaped with a delimiter row.
    ?assertMatch(
        {ok, <<
            "<table id=\"the-table\">\n"
            "<thead>\n"
            "<tr>\n"
            "<th>a</th>\n"
            "<th>b</th>\n"
            "</tr>\n"
            "</thead>\n"
            "<tbody>\n"
            "<tr>\n"
            "<td>d</td>\n"
            "<td>e</td>\n"
            "</tr>\n"
            "</tbody>\n"
            "</table>\n"/utf8
        >>},
        markdown:to_html_with_options(<<"|a|b|\n|-|-|\n|d|e|\n{:#the-table}\n"/utf8>>, ?ial_gfm),
        "should apply a following block IAL id to a GFM table"
    ).

-spec test_earmark_table_block_ial_disabled(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_table_block_ial_disabled(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/table_test.exs
    %% Without attribute_list_flow, the IAL-looking line remains table content.
    ?assertMatch(
        {ok, <<
            "<table>\n"
            "<thead>\n"
            "<tr>\n"
            "<th>a</th>\n"
            "<th>b</th>\n"
            "</tr>\n"
            "</thead>\n"
            "<tbody>\n"
            "<tr>\n"
            "<td>d</td>\n"
            "<td>e</td>\n"
            "</tr>\n"
            "<tr>\n"
            "<td>{:#the-table}</td>\n"
            "<td></td>\n"
            "</tr>\n"
            "</tbody>\n"
            "</table>\n"/utf8
        >>},
        markdown:to_html_with_options(<<"|a|b|\n|-|-|\n|d|e|\n{:#the-table}\n"/utf8>>, markdown_options:gfm()),
        "should leave table block IAL text as table content when attribute_list_flow is disabled"
    ).

-spec test_earmark_table_block_ial_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_table_block_ial_mdast_attributes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/table_test.exs
    %% This project follows GFM table syntax, so the source sample is shaped with a delimiter row.
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    ial(
                        markdown_mdast_node:table(#markdown_mdast_table{
                            align = ?'vec!'([markdown_align_kind:none(), markdown_align_kind:none()]),
                            children = ?'vec!'([
                                markdown_mdast_node:table_row(#markdown_mdast_table_row{
                                    children = ?'vec!'([
                                        markdown_mdast_node:table_cell(#markdown_mdast_table_cell{
                                            children = ?'vec!'([
                                                markdown_mdast_node:text(#markdown_mdast_text{
                                                    value = <<"a">>,
                                                    position = {some, markdown_unist_position:new(1, 2, 1, 1, 3, 2)}
                                                })
                                            ]),
                                            position = {some, markdown_unist_position:new(1, 1, 0, 1, 3, 2)}
                                        }),
                                        markdown_mdast_node:table_cell(#markdown_mdast_table_cell{
                                            children = ?'vec!'([
                                                markdown_mdast_node:text(#markdown_mdast_text{
                                                    value = <<"b">>,
                                                    position = {some, markdown_unist_position:new(1, 4, 3, 1, 5, 4)}
                                                })
                                            ]),
                                            position = {some, markdown_unist_position:new(1, 3, 2, 1, 6, 5)}
                                        })
                                    ]),
                                    position = {some, markdown_unist_position:new(1, 1, 0, 1, 6, 5)}
                                }),
                                markdown_mdast_node:table_row(#markdown_mdast_table_row{
                                    children = ?'vec!'([
                                        markdown_mdast_node:table_cell(#markdown_mdast_table_cell{
                                            children = ?'vec!'([
                                                markdown_mdast_node:text(#markdown_mdast_text{
                                                    value = <<"d">>,
                                                    position = {some, markdown_unist_position:new(3, 2, 13, 3, 3, 14)}
                                                })
                                            ]),
                                            position = {some, markdown_unist_position:new(3, 1, 12, 3, 3, 14)}
                                        }),
                                        markdown_mdast_node:table_cell(#markdown_mdast_table_cell{
                                            children = ?'vec!'([
                                                markdown_mdast_node:text(#markdown_mdast_text{
                                                    value = <<"e">>,
                                                    position = {some, markdown_unist_position:new(3, 4, 15, 3, 5, 16)}
                                                })
                                            ]),
                                            position = {some, markdown_unist_position:new(3, 3, 14, 3, 6, 17)}
                                        })
                                    ]),
                                    position = {some, markdown_unist_position:new(3, 1, 12, 3, 6, 17)}
                                })
                            ]),
                            position = {some, markdown_unist_position:new(1, 1, 0, 3, 6, 17)}
                        }),
                        ?'vec!'([markdown_mdast_attribute:new(<<"id">>, <<"the-table">>)])
                    )
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 5, 1, 32)}
            })},
        markdown:to_mdast(<<"|a|b|\n|-|-|\n|d|e|\n{:#the-table}\n"/utf8>>, ?ial_gfm_parse),
        "should apply a following block IAL id to table mdast"
    ).

-spec test_earmark_table_span_ial_link_attribute(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_table_span_ial_link_attribute(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/table_test.exs
    %% This project follows GFM table syntax, so the source sample is shaped with a delimiter row.
    ?assertMatch(
        {ok, <<
            "<table>\n"
            "<thead>\n"
            "<tr>\n"
            "<th>a</th>\n"
            "<th>b</th>\n"
            "<th>c</th>\n"
            "</tr>\n"
            "</thead>\n"
            "<tbody>\n"
            "<tr>\n"
            "<td>d</td>\n"
            "<td>e</td>\n"
            "<td><a href=\"url\" target=\"blank\">link</a></td>\n"
            "</tr>\n"
            "</tbody>\n"
            "</table>\n"/utf8
        >>},
        markdown:to_html_with_options(
            <<"|a|b|c|\n|-|-|-|\n|d|e|[link](url){:target=blank}|\n"/utf8>>, ?ial_gfm_span
        ),
        "should apply a span IAL attribute to a link inside a GFM table cell"
    ).

-spec test_earmark_table_span_ial_link_disabled(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_table_span_ial_link_disabled(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/table_test.exs
    %% This project follows GFM table syntax, so the source sample is shaped with a delimiter row.
    ?assertMatch(
        {ok, <<
            "<table>\n"
            "<thead>\n"
            "<tr>\n"
            "<th>a</th>\n"
            "<th>b</th>\n"
            "<th>c</th>\n"
            "</tr>\n"
            "</thead>\n"
            "<tbody>\n"
            "<tr>\n"
            "<td>d</td>\n"
            "<td>e</td>\n"
            "<td><a href=\"url\">link</a>{:target=blank}</td>\n"
            "</tr>\n"
            "</tbody>\n"
            "</table>\n"/utf8
        >>},
        markdown:to_html_with_options(<<"|a|b|c|\n|-|-|-|\n|d|e|[link](url){:target=blank}|\n"/utf8>>, ?ial_gfm),
        "should leave table-cell span IAL text literal when attribute_list_text is disabled"
    ).

-spec test_earmark_table_span_ial_link_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_table_span_ial_link_mdast_attributes(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/table_test.exs
    %% This project follows GFM table syntax, so the source sample is shaped with a delimiter row.
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    markdown_mdast_node:table(#markdown_mdast_table{
                        align = ?'vec!'([
                            markdown_align_kind:none(),
                            markdown_align_kind:none(),
                            markdown_align_kind:none()
                        ]),
                        children = ?'vec!'([
                            markdown_mdast_node:table_row(#markdown_mdast_table_row{
                                children = ?'vec!'([
                                    markdown_mdast_node:table_cell(#markdown_mdast_table_cell{
                                        children = ?'vec!'([
                                            markdown_mdast_node:text(#markdown_mdast_text{
                                                value = <<"a">>,
                                                position = {some, markdown_unist_position:new(1, 2, 1, 1, 3, 2)}
                                            })
                                        ]),
                                        position = {some, markdown_unist_position:new(1, 1, 0, 1, 3, 2)}
                                    }),
                                    markdown_mdast_node:table_cell(#markdown_mdast_table_cell{
                                        children = ?'vec!'([
                                            markdown_mdast_node:text(#markdown_mdast_text{
                                                value = <<"b">>,
                                                position = {some, markdown_unist_position:new(1, 4, 3, 1, 5, 4)}
                                            })
                                        ]),
                                        position = {some, markdown_unist_position:new(1, 3, 2, 1, 5, 4)}
                                    }),
                                    markdown_mdast_node:table_cell(#markdown_mdast_table_cell{
                                        children = ?'vec!'([
                                            markdown_mdast_node:text(#markdown_mdast_text{
                                                value = <<"c">>,
                                                position = {some, markdown_unist_position:new(1, 6, 5, 1, 7, 6)}
                                            })
                                        ]),
                                        position = {some, markdown_unist_position:new(1, 5, 4, 1, 8, 7)}
                                    })
                                ]),
                                position = {some, markdown_unist_position:new(1, 1, 0, 1, 8, 7)}
                            }),
                            markdown_mdast_node:table_row(#markdown_mdast_table_row{
                                children = ?'vec!'([
                                    markdown_mdast_node:table_cell(#markdown_mdast_table_cell{
                                        children = ?'vec!'([
                                            markdown_mdast_node:text(#markdown_mdast_text{
                                                value = <<"d">>,
                                                position = {some, markdown_unist_position:new(3, 2, 17, 3, 3, 18)}
                                            })
                                        ]),
                                        position = {some, markdown_unist_position:new(3, 1, 16, 3, 3, 18)}
                                    }),
                                    markdown_mdast_node:table_cell(#markdown_mdast_table_cell{
                                        children = ?'vec!'([
                                            markdown_mdast_node:text(#markdown_mdast_text{
                                                value = <<"e">>,
                                                position = {some, markdown_unist_position:new(3, 4, 19, 3, 5, 20)}
                                            })
                                        ]),
                                        position = {some, markdown_unist_position:new(3, 3, 18, 3, 5, 20)}
                                    }),
                                    markdown_mdast_node:table_cell(#markdown_mdast_table_cell{
                                        children = ?'vec!'([
                                            ial(
                                                markdown_mdast_node:link(#markdown_mdast_link{
                                                    children = ?'vec!'([
                                                        markdown_mdast_node:text(#markdown_mdast_text{
                                                            value = <<"link">>,
                                                            position =
                                                                {some,
                                                                    markdown_unist_position:new(
                                                                        3, 7, 22, 3, 11, 26
                                                                    )}
                                                        })
                                                    ]),
                                                    position = {some, markdown_unist_position:new(3, 6, 21, 3, 17, 32)},
                                                    url = <<"url">>,
                                                    title = none
                                                }),
                                                ?'vec!'([
                                                    markdown_mdast_attribute:new(<<"target">>, <<"blank">>)
                                                ])
                                            )
                                        ]),
                                        position = {some, markdown_unist_position:new(3, 5, 20, 3, 33, 48)}
                                    })
                                ]),
                                position = {some, markdown_unist_position:new(3, 1, 16, 3, 33, 48)}
                            })
                        ]),
                        position = {some, markdown_unist_position:new(1, 1, 0, 3, 33, 48)}
                    })
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 4, 1, 49)}
            })},
        markdown:to_mdast(
            <<"|a|b|c|\n|-|-|-|\n|d|e|[link](url){:target=blank}|\n"/utf8>>, ?ial_gfm_span_parse
        ),
        "should apply a span IAL attribute to table-cell link mdast"
    ).

-spec test_earmark_ial_thematic_break_classes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_ial_thematic_break_classes(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/horizontal_rules_test.exs
    ?assertMatch(
        {ok, <<"<hr class=\"alpha beta\" />\n"/utf8>>},
        markdown:to_html_with_options(<<"---\n{:.alpha .beta}\n"/utf8>>, ?ial),
        "should apply a following block IAL class to a thematic break"
    ).

-spec test_earmark_ial_thematic_break_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_ial_thematic_break_mdast_attributes(_Config) ->
    %% Source:
    %% https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/horizontal_rules_test.exs
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    ial(
                        markdown_mdast_node:thematic_break(#markdown_mdast_thematic_break{
                            position = {some, markdown_unist_position:new(1, 1, 0, 1, 4, 3)}
                        }),
                        ?'vec!'([
                            markdown_mdast_attribute:new(<<"class">>, <<"alpha beta">>)
                        ])
                    )
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 3, 1, 20)}
            })},
        markdown:to_mdast(<<"---\n{:.alpha .beta}\n"/utf8>>, ?ial_parse),
        "should apply a following block IAL class to thematic break mdast"
    ).

-spec test_kramdown_ial_fenced_code_classes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_kramdown_ial_fenced_code_classes(_Config) ->
    %% Source: https://kramdown.gettalong.org/syntax.html#language-of-code-blocks
    ?assertMatch(
        {ok, <<"<pre class=\"alpha beta\"><code>hello\n</code></pre>\n"/utf8>>},
        markdown:to_html_with_options(<<"~~~\nhello\n~~~\n{:.alpha .beta}\n"/utf8>>, ?ial),
        "should apply a following block IAL class to fenced code"
    ).

-spec test_kramdown_ial_fenced_code_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_kramdown_ial_fenced_code_mdast_attributes(_Config) ->
    %% Source: https://kramdown.gettalong.org/syntax.html#language-of-code-blocks
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    ial(
                        markdown_mdast_node:code(#markdown_mdast_code{
                            value = <<"hello">>,
                            position = {some, markdown_unist_position:new(1, 1, 0, 3, 4, 13)},
                            lang = none,
                            meta = none
                        }),
                        ?'vec!'([
                            markdown_mdast_attribute:new(<<"class">>, <<"alpha beta">>)
                        ])
                    )
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 5, 1, 30)}
            })},
        markdown:to_mdast(<<"~~~\nhello\n~~~\n{:.alpha .beta}\n"/utf8>>, ?ial_parse),
        "should apply a following block IAL class to fenced code mdast"
    ).

-spec test_earmark_ial_missing_element_without_colon(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_earmark_ial_missing_element_without_colon(_Config) ->
    %% Source: https://github.com/RobertDober/earmark_parser/blob/master/test/acceptance/ast/ial_test.exs
    ?assertMatch(
        {ok, <<"<p>{.hello}</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"{.hello}\n"/utf8>>, ?ial),
        "should leave non-kramdown attribute syntax as paragraph text"
    ).

-spec test_kramdown_ial_heading_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_kramdown_ial_heading_attributes(_Config) ->
    %% Source: https://kramdown.gettalong.org/syntax.html#block-ials
    ?assertMatch(
        {ok, <<"<h1 id=\"heading-one\" class=\"primary\">Heading</h1>\n"/utf8>>},
        markdown:to_html_with_options(<<"# Heading\n{: #heading-one .primary}\n"/utf8>>, ?ial),
        "should apply block IAL attributes to the previous heading"
    ).

-spec test_kramdown_ial_heading_mdast_attributes(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_kramdown_ial_heading_mdast_attributes(_Config) ->
    %% Source: https://kramdown.gettalong.org/syntax.html#block-ials
    ?assertEqual(
        {ok,
            markdown_mdast_node:root(#markdown_mdast_root{
                children = ?'vec!'([
                    ial(
                        markdown_mdast_node:heading(#markdown_mdast_heading{
                            depth = 1,
                            children = ?'vec!'([
                                markdown_mdast_node:text(#markdown_mdast_text{
                                    value = <<"Heading">>,
                                    position = {some, markdown_unist_position:new(1, 3, 2, 1, 10, 9)}
                                })
                            ]),
                            position = {some, markdown_unist_position:new(1, 1, 0, 1, 10, 9)}
                        }),
                        ?'vec!'([
                            markdown_mdast_attribute:new(<<"id">>, <<"heading-one">>),
                            markdown_mdast_attribute:new(<<"class">>, <<"primary">>)
                        ])
                    )
                ]),
                position = {some, markdown_unist_position:new(1, 1, 0, 3, 1, 36)}
            })},
        markdown:to_mdast(<<"# Heading\n{: #heading-one .primary}\n"/utf8>>, ?ial_parse),
        "should apply block IAL attributes to heading mdast"
    ).

-spec test_kramdown_ial_paragraph_id(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_kramdown_ial_paragraph_id(_Config) ->
    %% Source: https://kramdown.gettalong.org/syntax.html#block-ials
    ?assertMatch(
        {ok, <<"<p id=\"para-one\">A simple paragraph with an ID attribute.</p>\n"/utf8>>},
        markdown:to_html_with_options(
            <<"A simple paragraph with an ID attribute.\n{: #para-one}\n"/utf8>>,
            ?ial
        ),
        "should apply a block IAL id to the previous paragraph"
    ).

-spec test_kramdown_ial_key_value_attribute(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_kramdown_ial_key_value_attribute(_Config) ->
    %% Source: https://kramdown.gettalong.org/syntax.html#block-ials
    ?assertMatch(
        {ok, <<"<p lang=\"en\" title=\"note\">Paragraph.</p>\n"/utf8>>},
        markdown:to_html_with_options(<<"Paragraph.\n{: lang=\"en\" title='note'}\n"/utf8>>, ?ial),
        "should apply key-value block IAL attributes to the previous paragraph"
    ).
