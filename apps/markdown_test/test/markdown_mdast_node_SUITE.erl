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
    test_mdast_node_constructor_defaults/1,
    test_mdast_node_footnote_conversion/1,
    test_mdast_node_ial_annotation_preservation/1,
    test_mdast_node_list_conversion/1,
    test_mdast_node_math_and_mdx_conversion/1,
    test_mdast_node_media_conversion/1,
    test_mdast_node_reference_conversion/1,
    test_mdast_node_span_ial_annotation_preservation/1
]).

%% Macros
-define(ial_parse, markdown_parse_options:default(#{extensions => [markdown_ial]})).
-define(ial_span_parse,
    markdown_parse_options:default(#{constructs => #{attribute_list_flow => true, attribute_list_text => true}})
).
-define(math_parse, markdown_parse_options:new(#{constructs => #{math_flow => true, math_text => true}})).
-define(mdx_parse, markdown_parse_options:mdx(#{})).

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
            test_mdast_node_constructor_defaults,
            test_mdast_node_footnote_conversion,
            test_mdast_node_ial_annotation_preservation,
            test_mdast_node_list_conversion,
            test_mdast_node_math_and_mdx_conversion,
            test_mdast_node_media_conversion,
            test_mdast_node_reference_conversion,
            test_mdast_node_span_ial_annotation_preservation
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

-spec test_mdast_node_constructor_defaults(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_constructor_defaults(_Config) ->
    Empty = markdown_vec:new(),
    ?assertEqual(
        #markdown_mdast_blockquote{children = Empty, position = none},
        markdown_mdast_blockquote:new(),
        "should expose stable blockquote constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_break{position = none},
        markdown_mdast_break:new(),
        "should expose stable break constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_code{value = <<>>, position = none, lang = none, meta = none},
        markdown_mdast_code:new(),
        "should expose stable code constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_definition{
            position = none,
            url = <<>>,
            title = none,
            identifier = <<>>,
            label = none
        },
        markdown_mdast_definition:new(),
        "should expose stable definition constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_delete{children = Empty, position = none},
        markdown_mdast_delete:new(),
        "should expose stable delete constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_emphasis{children = Empty, position = none},
        markdown_mdast_emphasis:new(),
        "should expose stable emphasis constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_footnote_definition{
            children = Empty,
            position = none,
            identifier = <<>>,
            label = none
        },
        markdown_mdast_footnote_definition:new(),
        "should expose stable footnote definition constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_footnote_reference{position = none, identifier = <<>>, label = none},
        markdown_mdast_footnote_reference:new(),
        "should expose stable footnote reference constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_heading{children = Empty, position = none, depth = 1},
        markdown_mdast_heading:new(),
        "should expose stable heading constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_html{value = <<>>, position = none},
        markdown_mdast_html:new(),
        "should expose stable HTML constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_image{position = none, alt = <<>>, url = <<>>, title = none},
        markdown_mdast_image:new(),
        "should expose stable image constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_image_reference{
            position = none,
            alt = <<>>,
            reference_kind = shortcut,
            identifier = <<>>,
            label = none
        },
        markdown_mdast_image_reference:new(),
        "should expose stable image-reference constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_inline_code{value = <<>>, position = none},
        markdown_mdast_inline_code:new(),
        "should expose stable inline-code constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_inline_math{value = <<>>, position = none},
        markdown_mdast_inline_math:new(),
        "should expose stable inline-math constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_link{children = Empty, position = none, url = <<>>, title = none},
        markdown_mdast_link:new(),
        "should expose stable link constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_link_reference{
            children = Empty,
            position = none,
            reference_kind = shortcut,
            identifier = <<>>,
            label = none
        },
        markdown_mdast_link_reference:new(),
        "should expose stable link-reference constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_list{children = Empty, position = none, ordered = false, start = none, spread = false},
        markdown_mdast_list:new(),
        "should expose stable list constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_list_item{children = Empty, position = none, spread = false, checked = none},
        markdown_mdast_list_item:new(),
        "should expose stable list-item constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_math{value = <<>>, position = none, meta = none},
        markdown_mdast_math:new(),
        "should expose stable math constructor defaults"
    ),
    ?assertEqual(
        #markdown_mdast_mdx_flow_expression{value = <<>>, position = none, stops = Empty},
        markdown_mdast_mdx_flow_expression:new(),
        "should expose stable MDX flow expression constructor defaults"
    ),
    ok.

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

-spec test_mdast_node_ial_annotation_preservation(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_mdast_node_ial_annotation_preservation(_Config) ->
    [Blockquote, Heading, Code] = root_children(
        <<"> quoted\n{:.quote}\n\n# Heading\n{: #title .primary}\n\n~~~\ncode\n~~~\n{: data-kind=\"sample\"}\n"/utf8>>,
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
    {ok, #markdown_mdast_node{inner = #markdown_mdast_root{children = Children}}} =
        markdown:to_mdast(Bytes, ParseOptions),
    markdown_vec:to_list(Children).

%% @private
-spec node_children(Node) -> Children when
    Node :: markdown_mdast_node:t(),
    Children :: [markdown_mdast_node:t()].
node_children(Node = #markdown_mdast_node{}) ->
    {some, Children} = markdown_mdast_node:children(Node),
    markdown_vec:to_list(Children).

%% @private
-spec assert_reference_text(Node, Value) -> ok when Node :: markdown_mdast_node:t(), Value :: unicode:unicode_binary().
assert_reference_text(Node, Value) ->
    ?assertMatch(
        #markdown_mdast_node{
            inner = #markdown_mdast_text{
                value = Value,
                position = {some, _}
            }
        },
        Node,
        "should keep reference-adjacent text"
    ),
    ok.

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
