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
    test_mdast_node_ial_annotation_preservation/1
]).

%% Macros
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
            test_mdast_node_common_block_conversion,
            test_mdast_node_common_inline_conversion,
            test_mdast_node_constructor_defaults,
            test_mdast_node_footnote_conversion,
            test_mdast_node_ial_annotation_preservation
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
