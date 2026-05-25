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
-module(markdown_mdast_node_SUITE).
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
    test_mdast_node_common_block_conversion/1,
    test_mdast_node_common_inline_conversion/1,
    test_mdast_compile_context_default_constructor/1,
    test_mdast_node_default_compile_path/1,
    test_mdast_node_frontmatter_and_thematic_break_conversion/1,
    test_mdast_node_footnote_conversion/1,
    test_mdast_node_ial_annotation_preservation/1,
    test_mdast_node_list_conversion/1,
    test_mdast_node_math_and_mdx_conversion/1,
    test_mdast_node_media_conversion/1,
    test_mdast_node_mdx_jsx_and_esm_conversion/1,
    test_mdast_node_reference_conversion/1,
    test_mdast_reference_new_contracts/1,
    test_mdast_node_root_paragraph_strong_conversion/1,
    test_mdast_node_span_ial_annotation_preservation/1,
    test_mdast_node_table_conversion/1
]).

%% Macros
-define(ial_parse, markdown_parse_options:default(#{extensions => [markdown_ial]})).
-define(ial_gfm_parse, markdown_parse_options:gfm(#{constructs => #{attribute_list_flow => true}})).
-define(ial_span_parse,
    markdown_parse_options:default(#{constructs => #{attribute_list_flow => true, attribute_list_text => true}})
).
-define(frontmatter_parse, markdown_parse_options:new(#{constructs => #{frontmatter => true}})).
-define(math_parse, markdown_parse_options:new(#{constructs => #{math_flow => true, math_text => true}})).
-define(mdx_parse, markdown_parse_options:mdx(#{})).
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
            test_mdast_node_common_block_conversion,
            test_mdast_node_common_inline_conversion,
            test_mdast_compile_context_default_constructor,
            test_mdast_node_default_compile_path,
            test_mdast_node_frontmatter_and_thematic_break_conversion,
            test_mdast_node_footnote_conversion,
            test_mdast_node_ial_annotation_preservation,
            test_mdast_node_list_conversion,
            test_mdast_node_math_and_mdx_conversion,
            test_mdast_node_media_conversion,
            test_mdast_node_mdx_jsx_and_esm_conversion,
            test_mdast_node_reference_conversion,
            test_mdast_reference_new_contracts,
            test_mdast_node_root_paragraph_strong_conversion,
            test_mdast_node_span_ial_annotation_preservation,
            test_mdast_node_table_conversion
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

-spec test_mdast_node_common_block_conversion(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_common_block_conversion(_Config) ->
    Markdown = <<
        "> quoted\n\n",
        "## Heading\n\n",
        "```erlang meta\n",
        "ok.\n",
        "```\n\n",
        "[a]: https://example.com \"Example\"\n\n",
        "<div>raw</div>"
    >>,
    [Blockquote, Heading, Code, Definition, Html] = root_children(Markdown, markdown_parse_options:default()),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_blockquote{
                children = #markdown_vec{},
                position = {some, _}
            }
        },
        Blockquote,
        "should convert blockquotes to Mdast blockquote nodes"
    ),
    [BlockquoteParagraph] = node_children(Blockquote),
    [BlockquoteText] = node_children(BlockquoteParagraph),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = <<"quoted">>,
                position = {some, _}
            }
        },
        BlockquoteText,
        "should keep blockquote child text"
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_heading{
                depth = 2,
                children = #markdown_vec{},
                position = {some, _}
            }
        },
        Heading,
        "should convert ATX headings to Mdast heading nodes"
    ),
    [HeadingText] = node_children(Heading),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = <<"Heading">>,
                position = {some, _}
            }
        },
        HeadingText,
        "should keep heading text"
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_code{
                value = <<"ok.">>,
                lang = {some, <<"erlang">>},
                meta = {some, <<"meta">>},
                position = {some, _}
            }
        },
        Code,
        "should convert fenced code info, meta, and value to Mdast code"
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_definition{
                url = <<"https://example.com">>,
                title = {some, <<"Example">>},
                identifier = <<"a">>,
                label = {some, <<"a">>},
                position = {some, _}
            }
        },
        Definition,
        "should convert link definitions to Mdast definition nodes"
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_html{
                value = <<"<div>raw</div>">>,
                position = {some, _}
            }
        },
        Html,
        "should convert raw HTML blocks to Mdast HTML nodes"
    ),
    ok.

-spec test_mdast_node_common_inline_conversion(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_common_inline_conversion(_Config) ->
    [Paragraph] = root_children(<<"*em* ~~gone~~\\\nnext"/utf8>>, markdown_parse_options:gfm()),
    [Emphasis, Space, Delete, Break, Text] = node_children(Paragraph),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_emphasis{
                children = #markdown_vec{},
                position = {some, _}
            }
        },
        Emphasis,
        "should convert emphasis to Mdast emphasis nodes"
    ),
    [EmphasisText] = node_children(Emphasis),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = <<"em">>,
                position = {some, _}
            }
        },
        EmphasisText,
        "should keep emphasis child text"
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = <<" ">>,
                position = {some, _}
            }
        },
        Space,
        "should keep text between inline nodes"
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_delete{
                children = #markdown_vec{},
                position = {some, _}
            }
        },
        Delete,
        "should convert GFM strikethrough to Mdast delete nodes"
    ),
    [DeleteText] = node_children(Delete),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = <<"gone">>,
                position = {some, _}
            }
        },
        DeleteText,
        "should keep delete child text"
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_break{
                position = {some, _}
            }
        },
        Break,
        "should convert hard breaks to Mdast break nodes"
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = <<"next">>,
                position = {some, _}
            }
        },
        Text,
        "should keep text after hard breaks"
    ),
    ok.

-spec test_mdast_compile_context_default_constructor(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_compile_context_default_constructor(_Config) ->
    Markdown = <<"text"/utf8>>,
    {ok, {Events, ParseState}} = markdown_parser:parse(Markdown, markdown_parse_options:default()),
    Bytes = markdown_parse_state:bytes(ParseState),
    CompileContext = markdown_mdast_compile_context:new(Events, Bytes),
    ?assertMatch(
        #markdown_mdast_compile_context{
            events = Events,
            bytes = Bytes,
            extensions = _,
            trees = #markdown_vec{},
            index = 0
        },
        CompileContext,
        "new/2 should build a compile context from parser events and bytes"
    ),
    ?assertEqual(
        markdown_extension_registry:default(),
        CompileContext#markdown_mdast_compile_context.extensions,
        "new/2 should use the default extension registry"
    ),
    ok.

-spec test_mdast_node_default_compile_path(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_default_compile_path(_Config) ->
    Markdown = <<"# Title\n\nBody"/utf8>>,
    ParseOptions = markdown_parse_options:default(),
    {ok, {Events, ParseState}} = markdown_parser:parse(Markdown, ParseOptions),
    {ok, DirectRoot} = markdown_mdast:compile(Events, markdown_parse_state:bytes(ParseState)),
    {ok, PublicRoot} = markdown:to_mdast(Markdown, ParseOptions),
    ?assertEqual(PublicRoot, DirectRoot, "compile/2 should match the public Mdast conversion path"),

    [Heading, Paragraph] = node_children(DirectRoot),
    [HeadingText] = node_children(Heading),
    [ParagraphText] = node_children(Paragraph),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_heading{
                depth = 1,
                position = {some, _}
            }
        },
        Heading,
        "direct compile/2 should preserve heading nodes"
    ),
    ?assertMatch(
        #markdown_mdast_node{inner = #markdown_mdast_text{value = <<"Title">>}},
        HeadingText,
        "direct compile/2 should preserve heading text"
    ),
    ?assertMatch(
        #markdown_mdast_node{inner = #markdown_mdast_text{value = <<"Body">>}},
        ParagraphText,
        "direct compile/2 should preserve paragraph text"
    ),
    ok.

-spec test_mdast_node_root_paragraph_strong_conversion(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_root_paragraph_strong_conversion(_Config) ->
    Root =
        #markdown_mdast_node{inner = #markdown_mdast_root{children = Children, position = {some, _}}} =
        root_node(<<"**strong** text"/utf8>>, markdown_parse_options:default()),
    ?assertEqual(1, markdown_vec:size(Children), "should keep a single paragraph under the root"),
    [Paragraph] = markdown_vec:to_list(Children),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_paragraph{
                children = #markdown_vec{},
                position = {some, _}
            }
        },
        Paragraph,
        "should convert paragraph input to Mdast paragraph nodes"
    ),
    [Strong, SpaceText] = node_children(Paragraph),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_strong{
                children = #markdown_vec{},
                position = {some, _}
            }
        },
        Strong,
        "should convert double emphasis to Mdast strong nodes"
    ),
    [StrongText] = node_children(Strong),
    assert_text(StrongText, <<"strong">>, "should keep strong child text"),
    assert_text(SpaceText, <<" text">>, "should keep paragraph text after strong nodes"),
    ?assertMatch(#markdown_mdast_node{inner = #markdown_mdast_root{}}, Root),
    ok.

-spec test_mdast_node_footnote_conversion(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_footnote_conversion(_Config) ->
    [Definition, Paragraph] = root_children(<<"[^note]: footnote\n\nUse [^note]."/utf8>>, markdown_parse_options:gfm()),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_footnote_definition{
                children = #markdown_vec{},
                identifier = <<"note">>,
                label = {some, <<"note">>},
                position = {some, _}
            }
        },
        Definition,
        "should convert GFM footnote definitions to Mdast nodes"
    ),
    [DefinitionParagraph] = node_children(Definition),
    [DefinitionText] = node_children(DefinitionParagraph),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = <<"footnote">>,
                position = {some, _}
            }
        },
        DefinitionText,
        "should keep footnote definition text"
    ),
    [Before, Reference, After] = node_children(Paragraph),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = <<"Use ">>,
                position = {some, _}
            }
        },
        Before,
        "should keep text before footnote references"
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_footnote_reference{
                identifier = <<"note">>,
                label = {some, <<"note">>},
                position = {some, _}
            }
        },
        Reference,
        "should convert GFM footnote references to Mdast nodes"
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = <<".">>,
                position = {some, _}
            }
        },
        After,
        "should keep text after footnote references"
    ),
    ok.

-spec test_mdast_node_media_conversion(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_media_conversion(_Config) ->
    [Paragraph] = root_children(
        <<"[link](https://example.com \"Title\") ![alt](img.png \"Image\")"/utf8>>,
        markdown_parse_options:default()
    ),
    [Link, Space, Image] = node_children(Paragraph),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_link{
                url = <<"https://example.com">>,
                title = {some, <<"Title">>},
                children = #markdown_vec{},
                position = {some, _}
            }
        },
        Link,
        "should convert resource links to Mdast link nodes"
    ),
    [LinkText] = node_children(Link),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = <<"link">>,
                position = {some, _}
            }
        },
        LinkText,
        "should keep resource link child text"
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = <<" ">>,
                position = {some, _}
            }
        },
        Space,
        "should keep text between media nodes"
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_image{
                alt = <<"alt">>,
                url = <<"img.png">>,
                title = {some, <<"Image">>},
                position = {some, _}
            }
        },
        Image,
        "should convert resource images to Mdast image nodes"
    ),
    ok.

-spec test_mdast_node_reference_conversion(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_reference_conversion(_Config) ->
    [Definition, Paragraph] = root_children(
        <<"[x]: /url \"title\"\n\nUse [x] [x][] [label][x] and ![x] ![x][] ![alt][x]."/utf8>>,
        markdown_parse_options:default()
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_definition{
                identifier = <<"x">>,
                label = {some, <<"x">>},
                url = <<"/url">>,
                title = {some, <<"title">>},
                position = {some, _}
            }
        },
        Definition,
        "should keep the reference definition used by media references"
    ),
    [
        Before,
        ShortcutLink,
        LinkSpace1,
        CollapsedLink,
        LinkSpace2,
        FullLink,
        Middle,
        ShortcutImage,
        ImageSpace1,
        CollapsedImage,
        ImageSpace2,
        FullImage,
        After
    ] = node_children(Paragraph),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = <<"Use ">>,
                position = {some, _}
            }
        },
        Before,
        "should keep leading reference text"
    ),
    assert_reference_text(LinkSpace1, <<" ">>),
    assert_reference_text(LinkSpace2, <<" ">>),
    assert_reference_text(Middle, <<" and ">>),
    assert_reference_text(ImageSpace1, <<" ">>),
    assert_reference_text(ImageSpace2, <<" ">>),
    assert_reference_text(After, <<".">>),
    assert_link_reference(ShortcutLink, shortcut, <<"x">>, <<"x">>),
    assert_link_reference(CollapsedLink, collapsed, <<"x">>, <<"x">>),
    assert_link_reference(FullLink, full, <<"x">>, <<"label">>),
    assert_image_reference(ShortcutImage, shortcut, <<"x">>),
    assert_image_reference(CollapsedImage, collapsed, <<"x">>),
    assert_image_reference(FullImage, full, <<"alt">>),
    ok.

-spec test_mdast_reference_new_contracts(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_reference_new_contracts(_Config) ->
    ?assertEqual(
        #markdown_mdast_reference{
            kind = none,
            identifier = <<"identifier">>,
            label = <<"label">>
        },
        markdown_mdast_reference:new(none, <<"identifier">>, <<"label">>),
        "should preserve a resource reference without a kind"
    ),
    ?assertEqual(
        #markdown_mdast_reference{
            kind = {some, shortcut},
            identifier = <<"shortcut-id">>,
            label = <<"shortcut-label">>
        },
        markdown_mdast_reference:new({some, shortcut}, <<"shortcut-id">>, <<"shortcut-label">>),
        "should preserve shortcut reference fields"
    ),
    ?assertEqual(
        #markdown_mdast_reference{
            kind = {some, collapsed},
            identifier = <<"collapsed-id">>,
            label = <<"collapsed-label">>
        },
        markdown_mdast_reference:new({some, collapsed}, <<"collapsed-id">>, <<"collapsed-label">>),
        "should preserve collapsed reference fields"
    ),
    ?assertEqual(
        #markdown_mdast_reference{
            kind = {some, full},
            identifier = <<"full-id">>,
            label = <<"full-label">>
        },
        markdown_mdast_reference:new({some, full}, <<"full-id">>, <<"full-label">>),
        "should preserve full reference fields"
    ),
    ok.

-spec test_mdast_node_list_conversion(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_list_conversion(_Config) ->
    [OrderedList, TaskList] = root_children(
        <<"3. one\n4. two\n\n- [x] done\n- [ ] todo\n- plain"/utf8>>,
        markdown_parse_options:gfm()
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_list{
                ordered = true,
                start = {some, 3},
                spread = false,
                children = #markdown_vec{},
                position = {some, _}
            }
        },
        OrderedList,
        "should convert ordered lists to Mdast list nodes with start values"
    ),
    [FirstOrderedItem, SecondOrderedItem] = node_children(OrderedList),
    assert_list_item(FirstOrderedItem, none, false, <<"one">>),
    assert_list_item(SecondOrderedItem, none, false, <<"two">>),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_list{
                ordered = false,
                start = none,
                spread = false,
                children = #markdown_vec{},
                position = {some, _}
            }
        },
        TaskList,
        "should convert GFM task lists to Mdast list nodes"
    ),
    [CheckedItem, UncheckedItem, PlainItem] = node_children(TaskList),
    assert_list_item(CheckedItem, {some, true}, false, <<"done">>),
    assert_list_item(UncheckedItem, {some, false}, false, <<"todo">>),
    assert_list_item(PlainItem, none, false, <<"plain">>),
    ok.

-spec test_mdast_node_math_and_mdx_conversion(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_math_and_mdx_conversion(_Config) ->
    [Math, Paragraph] = root_children(<<"$$meta\nx + y\n$$\n\n`code` and $alpha$"/utf8>>, ?math_parse),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_math{
                value = <<"x + y">>,
                meta = {some, <<"meta">>},
                position = {some, _}
            }
        },
        Math,
        "should convert flow math to Mdast math nodes"
    ),
    [InlineCode, Text, InlineMath] = node_children(Paragraph),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_inline_code{
                value = <<"code">>,
                position = {some, _}
            }
        },
        InlineCode,
        "should convert code spans to Mdast inline-code nodes"
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = <<" and ">>,
                position = {some, _}
            }
        },
        Text,
        "should keep text between inline-code and inline-math nodes"
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_inline_math{
                value = <<"alpha">>,
                position = {some, _}
            }
        },
        InlineMath,
        "should convert inline math to Mdast inline-math nodes"
    ),
    [MdxFlowExpression] = root_children(<<"{alpha +\nbravo}"/utf8>>, ?mdx_parse),
    #markdown_mdast_node{
        inner = #markdown_mdast_mdx_flow_expression{
            value = <<"alpha +\nbravo">>,
            position = {some, _},
            stops = Stops
        }
    } = MdxFlowExpression,
    ?assert(markdown_vec:size(Stops) > 0, "should keep MDX flow expression stop data"),
    ok.

-spec test_mdast_node_mdx_jsx_and_esm_conversion(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_mdx_jsx_and_esm_conversion(_Config) ->
    [MdxEsm] = root_children(<<"import a from 'b'\nexport {a}"/utf8>>, ?swc_parse),
    #markdown_mdast_node{
        inner = #markdown_mdast_mdxjs_esm{
            value = <<"import a from 'b'\nexport {a}">>,
            position = {some, _},
            stops = MdxEsmStops
        }
    } = MdxEsm,
    assert_non_empty_stops(MdxEsmStops, "should keep MDX ESM stop data"),

    [FlowElement] = root_children(
        <<"<Box enabled title=\"Tom &amp; Jerry\" path='a&#x2F;b' {...props}>\nchild\n</Box>"/utf8>>,
        ?swc_parse
    ),
    #markdown_mdast_node{
        inner = #markdown_mdast_mdx_jsx_flow_element{
            name = {some, <<"Box">>},
            attributes = FlowAttributes,
            children = #markdown_vec{},
            position = {some, _}
        }
    } = FlowElement,
    [FlowProperty, FlowTitle, FlowPath, FlowExpression] = markdown_vec:to_list(FlowAttributes),
    ?assertMatch(
        #markdown_mdast_attribute_content{
            inner = {property, #markdown_mdast_mdx_jsx_attribute{name = <<"enabled">>, value = none}}
        },
        FlowProperty,
        "should keep JSX flow property attributes"
    ),
    assert_mdx_property_literal_attribute(FlowTitle, <<"title">>, <<"Tom & Jerry">>),
    assert_mdx_property_literal_attribute(FlowPath, <<"path">>, <<"a/b">>),
    assert_mdx_expression_attribute(FlowExpression, <<"...props">>),
    [FlowParagraph] = node_children(FlowElement),
    [FlowText] = node_children(FlowParagraph),
    assert_text(FlowText, <<"child">>, "should keep JSX flow child text"),

    [Paragraph] = root_children(<<"Text <Span value={count}>{label}</Span> done"/utf8>>, ?swc_parse),
    [BeforeText, TextElement, AfterText] = node_children(Paragraph),
    assert_text(BeforeText, <<"Text ">>, "should keep text before JSX text elements"),
    #markdown_mdast_node{
        inner = #markdown_mdast_mdx_jsx_text_element{
            name = {some, <<"Span">>},
            attributes = TextAttributes,
            children = #markdown_vec{},
            position = {some, _}
        }
    } = TextElement,
    [TextProperty] = markdown_vec:to_list(TextAttributes),
    assert_mdx_property_expression_attribute(TextProperty, <<"value">>, <<"count">>),
    [TextExpression] = node_children(TextElement),
    #markdown_mdast_node{
        inner = #markdown_mdast_mdx_text_expression{
            value = <<"label">>,
            position = {some, _},
            stops = TextExpressionStops
        }
    } = TextExpression,
    assert_non_empty_stops(TextExpressionStops, "should keep MDX text expression stop data"),
    assert_text(AfterText, <<" done">>, "should keep text after JSX text elements"),
    ok.

-spec test_mdast_node_ial_annotation_preservation(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_ial_annotation_preservation(_Config) ->
    [Blockquote, Heading, Code, Paragraph] = root_children(
        <<
            "> quoted\n{:.quote}\n\n",
            "# Heading\n{: #title .primary}\n\n",
            "~~~\ncode\n~~~\n{: data-kind=\"sample\"}\n\n",
            "Paragraph\n{:.body}\n"
        >>,
        ?ial_parse
    ),
    ?assertEqual(
        ?'vec!'([markdown_mdast_attribute:new(<<"class">>, <<"quote">>)]),
        markdown_ial:attributes(Blockquote),
        "should preserve blockquote IAL attributes on Mdast annotations"
    ),
    ?assertEqual(
        ?'vec!'([
            markdown_mdast_attribute:new(<<"id">>, <<"title">>),
            markdown_mdast_attribute:new(<<"class">>, <<"primary">>)
        ]),
        markdown_ial:attributes(Heading),
        "should preserve heading IAL attributes on Mdast annotations"
    ),
    ?assertEqual(
        ?'vec!'([markdown_mdast_attribute:new(<<"data-kind">>, <<"sample">>)]),
        markdown_ial:attributes(Code),
        "should preserve code-block IAL attributes on Mdast annotations"
    ),
    ?assertEqual(
        ?'vec!'([markdown_mdast_attribute:new(<<"class">>, <<"body">>)]),
        markdown_ial:attributes(Paragraph),
        "should preserve paragraph IAL attributes on Mdast annotations"
    ),
    ok.

-spec test_mdast_node_table_conversion(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_table_conversion(_Config) ->
    [Table] = root_children(
        <<"| Left | Center | Right |\n| :--- | :---: | ---: |\n| **a** | b | c |\n{:.wide}\n"/utf8>>,
        ?ial_gfm_parse
    ),
    #markdown_mdast_node{
        inner = #markdown_mdast_table{
            align = Align,
            children = #markdown_vec{},
            position = {some, _}
        }
    } = Table,
    ?assertEqual(
        [markdown_align_kind:left(), markdown_align_kind:center(), markdown_align_kind:right()],
        markdown_vec:to_list(Align),
        "should keep GFM table column alignment"
    ),
    ?assertEqual(
        ?'vec!'([markdown_mdast_attribute:new(<<"class">>, <<"wide">>)]),
        markdown_ial:attributes(Table),
        "should preserve table IAL attributes on Mdast annotations"
    ),
    [HeaderRow, BodyRow] = node_children(Table),
    assert_table_row(HeaderRow, [<<"Left">>, <<"Center">>, <<"Right">>]),
    [StrongCell, PlainCell, RightCell] = node_children(BodyRow),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_table_cell{
                children = #markdown_vec{},
                position = {some, _}
            }
        },
        StrongCell,
        "should convert GFM table cells to Mdast table-cell nodes"
    ),
    [Strong] = node_children(StrongCell),
    [StrongText] = node_children(Strong),
    assert_text(StrongText, <<"a">>, "should keep strong phrasing inside table cells"),
    assert_table_cell_text(PlainCell, <<"b">>),
    assert_table_cell_text(RightCell, <<"c">>),
    ok.

-spec test_mdast_node_frontmatter_and_thematic_break_conversion(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_frontmatter_and_thematic_break_conversion(_Config) ->
    [Yaml] = root_children(<<"---\ntitle: YAML\n---"/utf8>>, ?frontmatter_parse),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_yaml{
                value = <<"title: YAML">>,
                position = {some, _}
            }
        },
        Yaml,
        "should convert YAML frontmatter to Mdast YAML nodes"
    ),
    [Toml] = root_children(<<"+++\ntitle = \"TOML\"\n+++"/utf8>>, ?frontmatter_parse),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_toml{
                value = <<"title = \"TOML\"">>,
                position = {some, _}
            }
        },
        Toml,
        "should convert TOML frontmatter to Mdast TOML nodes"
    ),
    [ThematicBreak] = root_children(<<"***\n{:.rule}\n"/utf8>>, ?ial_parse),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_thematic_break{
                position = {some, _}
            }
        },
        ThematicBreak,
        "should convert thematic breaks to Mdast thematic-break nodes"
    ),
    ?assertEqual(
        ?'vec!'([markdown_mdast_attribute:new(<<"class">>, <<"rule">>)]),
        markdown_ial:attributes(ThematicBreak),
        "should preserve thematic-break IAL attributes on Mdast annotations"
    ),
    ok.

-spec test_mdast_node_span_ial_annotation_preservation(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_span_ial_annotation_preservation(_Config) ->
    [Definition, Paragraph] = root_children(
        <<
            "[ref]: /image \"Ref\"\n\n",
            "[link](url){: .link} ![alt](img){:#img} ",
            "`code`{: data-kind=sample} ![ref]{:.ref}\n"
        >>,
        ?ial_span_parse
    ),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_definition{
                identifier = <<"ref">>,
                label = {some, <<"ref">>},
                url = <<"/image">>,
                title = {some, <<"Ref">>}
            }
        },
        Definition,
        "should parse the image-reference definition for span IAL coverage"
    ),
    [Link, Space1, Image, Space2, InlineCode, Space3, ImageReference] = node_children(Paragraph),
    assert_reference_text(Space1, <<" ">>),
    assert_reference_text(Space2, <<" ">>),
    assert_reference_text(Space3, <<" ">>),
    ?assertEqual(
        ?'vec!'([markdown_mdast_attribute:new(<<"class">>, <<"link">>)]),
        markdown_ial:attributes(Link),
        "should preserve link IAL attributes on Mdast annotations"
    ),
    ?assertEqual(
        ?'vec!'([markdown_mdast_attribute:new(<<"id">>, <<"img">>)]),
        markdown_ial:attributes(Image),
        "should preserve image IAL attributes on Mdast annotations"
    ),
    ?assertEqual(
        ?'vec!'([markdown_mdast_attribute:new(<<"data-kind">>, <<"sample">>)]),
        markdown_ial:attributes(InlineCode),
        "should preserve inline-code IAL attributes on Mdast annotations"
    ),
    ?assertEqual(
        ?'vec!'([markdown_mdast_attribute:new(<<"class">>, <<"ref">>)]),
        markdown_ial:attributes(ImageReference),
        "should preserve image-reference IAL attributes on Mdast annotations"
    ),
    ok.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec root_children(Bytes, ParseOptions) -> Children when
    Bytes :: unicode:unicode_binary(),
    ParseOptions :: markdown_parse_options:t(),
    Children :: [markdown_mdast_node:t()].
root_children(Bytes, ParseOptions) ->
    #markdown_mdast_node{inner = #markdown_mdast_root{children = Children}} = root_node(Bytes, ParseOptions),
    markdown_vec:to_list(Children).

%% @private
-spec root_node(Bytes, ParseOptions) -> Root when
    Bytes :: unicode:unicode_binary(),
    ParseOptions :: markdown_parse_options:t(),
    Root :: markdown_mdast_node:t().
root_node(Bytes, ParseOptions) ->
    {ok, Root = #markdown_mdast_node{inner = #markdown_mdast_root{}}} = markdown:to_mdast(Bytes, ParseOptions),
    Root.

%% @private
-spec node_children(Node) -> Children when
    Node :: markdown_mdast_node:t(),
    Children :: [markdown_mdast_node:t()].
node_children(Node = #markdown_mdast_node{}) ->
    {some, Children} = markdown_mdast_node:children(Node),
    markdown_vec:to_list(Children).

%% @private
-spec assert_text(Node, Value, Message) -> ok when
    Node :: markdown_mdast_node:t(),
    Value :: unicode:unicode_binary(),
    Message :: string().
assert_text(Node, Value, Message) ->
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = Value,
                position = {some, _}
            }
        },
        Node,
        Message
    ),
    ok.

%% @private
-spec assert_non_empty_stops(Stops, Message) -> ok when
    Stops :: markdown_vec:t(markdown_mdast_stop:t()), Message :: string().
assert_non_empty_stops(Stops = #markdown_vec{}, Message) ->
    ?assert(markdown_vec:size(Stops) > 0, Message),
    ok.

%% @private
-spec assert_mdx_expression_attribute(AttributeContent, Value) -> ok when
    AttributeContent :: markdown_mdast_attribute_content:t(),
    Value :: unicode:unicode_binary().
assert_mdx_expression_attribute(AttributeContent, Value) ->
    #markdown_mdast_attribute_content{
        inner = {expression, #markdown_mdast_mdx_jsx_expression_attribute{value = Value, stops = Stops}}
    } = AttributeContent,
    assert_non_empty_stops(Stops, "should keep JSX expression attribute stop data"),
    ok.

%% @private
-spec assert_mdx_property_expression_attribute(AttributeContent, Name, Value) -> ok when
    AttributeContent :: markdown_mdast_attribute_content:t(),
    Name :: unicode:unicode_binary(),
    Value :: unicode:unicode_binary().
assert_mdx_property_expression_attribute(AttributeContent, Name, Value) ->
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
    assert_non_empty_stops(Stops, "should keep JSX property expression stop data"),
    ok.

%% @private
-spec assert_mdx_property_literal_attribute(AttributeContent, Name, Value) -> ok when
    AttributeContent :: markdown_mdast_attribute_content:t(),
    Name :: unicode:unicode_binary(),
    Value :: unicode:unicode_binary().
assert_mdx_property_literal_attribute(AttributeContent, Name, Value) ->
    ?assertMatch(
        #markdown_mdast_attribute_content{
            inner =
                {property, #markdown_mdast_mdx_jsx_attribute{
                    name = Name,
                    value = {some, #markdown_mdast_attribute_value{inner = {literal, Value}}}
                }}
        },
        AttributeContent,
        "should keep decoded JSX literal attribute values"
    ),
    ok.

%% @private
-spec assert_reference_text(Node, Value) -> ok when Node :: markdown_mdast_node:t(), Value :: unicode:unicode_binary().
assert_reference_text(Node, Value) ->
    assert_text(Node, Value, "should keep reference-adjacent text").

%% @private
-spec assert_table_row(Node, Texts) -> ok when Node :: markdown_mdast_node:t(), Texts :: [unicode:unicode_binary()].
assert_table_row(Node, Texts) ->
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_table_row{
                children = #markdown_vec{},
                position = {some, _}
            }
        },
        Node,
        "should convert GFM table rows to Mdast table-row nodes"
    ),
    Cells = node_children(Node),
    ?assertEqual(length(Texts), length(Cells), "should keep expected table cell count"),
    lists:foreach(
        fun({Cell, Text}) ->
            assert_table_cell_text(Cell, Text)
        end,
        lists:zip(Cells, Texts)
    ),
    ok.

%% @private
-spec assert_table_cell_text(Node, Text) -> ok when
    Node :: markdown_mdast_node:t(), Text :: unicode:unicode_binary().
assert_table_cell_text(Node, Text) ->
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_table_cell{
                children = #markdown_vec{},
                position = {some, _}
            }
        },
        Node,
        "should convert GFM table cells to Mdast table-cell nodes"
    ),
    [Child] = node_children(Node),
    assert_text(Child, Text, "should keep table-cell text").

%% @private
-spec assert_link_reference(Node, ReferenceKind, Identifier, Text) -> ok when
    Node :: markdown_mdast_node:t(),
    ReferenceKind :: markdown_mdast_reference:kind(),
    Identifier :: unicode:unicode_binary(),
    Text :: unicode:unicode_binary().
assert_link_reference(Node, ReferenceKind, Identifier, Text) ->
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_link_reference{
                reference_kind = ReferenceKind,
                identifier = Identifier,
                label = {some, Identifier},
                children = #markdown_vec{},
                position = {some, _}
            }
        },
        Node,
        "should convert reference links to Mdast link-reference nodes"
    ),
    [Child] = node_children(Node),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = Text,
                position = {some, _}
            }
        },
        Child,
        "should keep link-reference child text"
    ),
    ok.

%% @private
-spec assert_image_reference(Node, ReferenceKind, Alt) -> ok when
    Node :: markdown_mdast_node:t(),
    ReferenceKind :: markdown_mdast_reference:kind(),
    Alt :: unicode:unicode_binary().
assert_image_reference(Node, ReferenceKind, Alt) ->
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_image_reference{
                reference_kind = ReferenceKind,
                identifier = <<"x">>,
                label = {some, <<"x">>},
                alt = Alt,
                position = {some, _}
            }
        },
        Node,
        "should convert reference images to Mdast image-reference nodes"
    ),
    ok.

%% @private
-spec assert_list_item(Node, Checked, Spread, Text) -> ok when
    Node :: markdown_mdast_node:t(),
    Checked :: markdown_option:t(boolean()),
    Spread :: boolean(),
    Text :: unicode:unicode_binary().
assert_list_item(Node, Checked, Spread, Text) ->
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_list_item{
                checked = Checked,
                spread = Spread,
                children = #markdown_vec{},
                position = {some, _}
            }
        },
        Node,
        "should convert list item metadata to Mdast list-item nodes"
    ),
    [Paragraph] = node_children(Node),
    [Child] = node_children(Paragraph),
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = Text,
                position = {some, _}
            }
        },
        Child,
        "should keep list-item paragraph text"
    ),
    ok.
