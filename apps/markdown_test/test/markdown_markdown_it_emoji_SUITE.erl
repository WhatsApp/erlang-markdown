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
-module(markdown_markdown_it_emoji_SUITE).
-moduledoc """

""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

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
    test_markdown_it_emoji_default_literal/1,
    test_markdown_it_emoji_direct_names/1,
    test_markdown_it_emoji_aliases/1,
    test_markdown_it_emoji_shortcut_boundaries/1,
    test_markdown_it_emoji_autolink_boundaries/1
]).

%% Macros
-define(emoji_options, markdown_options:default(#{extensions => [markdown_extension_test_emoji]})).
-define(emoji_blush, <<16#1F60A/utf8>>).
-define(emoji_confused, <<16#1F615/utf8>>).
-define(emoji_joy, <<16#1F602/utf8>>).
-define(emoji_kissing_heart, <<16#1F618/utf8>>).
-define(emoji_laughing, <<16#1F606/utf8>>).
-define(emoji_smile, <<16#1F604/utf8>>).
-define(emoji_smiley, <<16#1F603/utf8>>).
-define(emoji_stuck_out_tongue, <<16#1F61B/utf8>>).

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
            test_markdown_it_emoji_default_literal,
            test_markdown_it_emoji_direct_names,
            test_markdown_it_emoji_aliases,
            test_markdown_it_emoji_shortcut_boundaries,
            test_markdown_it_emoji_autolink_boundaries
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

-spec test_markdown_it_emoji_default_literal(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_emoji_default_literal(_Config) ->
    %% Sources:
    %% https://github.com/markdown-it/markdown-it-emoji/blob/master/test/fixtures/default/emojis.txt
    %% https://github.com/markdown-it/markdown-it-emoji/blob/master/test/fixtures/default/aliases.txt
    ?assertEqual(
        {ok, <<"<p>:smile: :)</p>\n">>},
        markdown:to_html(<<":smile: :)\n">>),
        "should keep markdown-it emoji syntax literal without the extension"
    ).

-spec test_markdown_it_emoji_direct_names(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_emoji_direct_names(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-emoji/blob/master/test/fixtures/default/emojis.txt
    Smile = ?emoji_smile,
    Laughing = ?emoji_laughing,
    Joy = ?emoji_joy,
    Blush = ?emoji_blush,
    KissingHeart = ?emoji_kissing_heart,
    ?assertEqual(
        {ok, <<"<p>", Smile/bytes, " test <strong>1</strong></p>\n">>},
        markdown:to_html_with_options(<<":smile: test __1__\n">>, ?emoji_options),
        "should render a direct emoji name at the start of a text token"
    ),
    ?assertEqual(
        {ok, <<"<p>test <strong>2</strong> ", Laughing/bytes, "</p>\n">>},
        markdown:to_html_with_options(<<"test __2__ :laughing:\n">>, ?emoji_options),
        "should render a direct emoji name at the end of a text token"
    ),
    ?assertEqual(
        {ok, <<"<p>aaa ", Joy/bytes, " bbb ", Blush/bytes, " ccc ", KissingHeart/bytes, " ddd</p>\n">>},
        markdown:to_html_with_options(<<"aaa :joy: bbb :blush: ccc :kissing_heart: ddd\n">>, ?emoji_options),
        "should render multiple markdown-it emoji names in one paragraph"
    ),
    ?assertEqual(
        {ok, <<"<p>", Joy/bytes, " :qwerty:</p>\n">>},
        markdown:to_html_with_options(<<":joy: :qwerty:\n">>, ?emoji_options),
        "should leave unknown emoji names literal"
    ).

-spec test_markdown_it_emoji_aliases(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_emoji_aliases(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-emoji/blob/master/test/fixtures/default/aliases.txt
    Smiley = ?emoji_smiley,
    Smile = ?emoji_smile,
    Confused = ?emoji_confused,
    ?assertEqual(
        {ok, <<"<p>", Smiley/bytes, " ", Smiley/bytes, "</p>\n">>},
        markdown:to_html_with_options(<<":) :smiley:\n">>, ?emoji_options),
        "should render a shortcut alias and its direct name to the same emoji"
    ),
    ?assertEqual(
        {ok, <<"<p>", Smile/bytes, " ", Smile/bytes, "</p>\n">>},
        markdown:to_html_with_options(<<":D :-D\n">>, ?emoji_options),
        "should render different aliases for the same emoji"
    ),
    ?assertEqual(
        {ok, <<"<p>", Confused/bytes, " ", Confused/bytes, ". ", Confused/bytes, "</p>\n">>},
        markdown:to_html_with_options(<<":/ :/. :/\n">>, ?emoji_options),
        "should render punctuation-adjacent shortcut aliases"
    ).

-spec test_markdown_it_emoji_shortcut_boundaries(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_emoji_shortcut_boundaries(_Config) ->
    %% Sources:
    %% https://github.com/markdown-it/markdown-it-emoji/blob/master/test/fixtures/default/emojis.txt
    %% https://github.com/markdown-it/markdown-it-emoji/blob/master/test/fixtures/default/aliases.txt
    Smiley = ?emoji_smiley,
    StuckOutTongue = ?emoji_stuck_out_tongue,
    ?assertEqual(
        {ok, <<"<p>", Smiley/bytes, " :)123 :)abc</p>\n">>},
        markdown:to_html_with_options(<<":) :)123 :)abc\n">>, ?emoji_options),
        "should reject shortcut aliases before letters or digits"
    ),
    ?assertEqual(
        {ok, <<"<p>User:Preferences ", StuckOutTongue/bytes, "</p>\n">>},
        markdown:to_html_with_options(<<"User:Preferences :P\n">>, ?emoji_options),
        "should reject shortcut aliases inside words"
    ).

-spec test_markdown_it_emoji_autolink_boundaries(Config) -> markdown_test:testcase() when
    Config :: ct_suite:ct_config().
test_markdown_it_emoji_autolink_boundaries(_Config) ->
    %% Source:
    %% https://github.com/markdown-it/markdown-it-emoji/blob/master/test/fixtures/autolinks.txt
    Joy = ?emoji_joy,
    Markdown =
        <<
            "<http://www.example.org/foo:joy:bar> :joy:\n"
            "\n"
            "[bar](http://www.example.org/foo:joy:)\n"
        >>,
    Html =
        <<
            "<p><a href=\"http://www.example.org/foo:joy:bar\">"
            "http://www.example.org/foo:joy:bar</a> ",
            Joy/bytes,
            "</p>\n"
            "<p><a href=\"http://www.example.org/foo:joy:\">bar</a></p>\n"
        >>,
    ?assertEqual(
        {ok, Html},
        markdown:to_html_with_options(Markdown, ?emoji_options),
        "should not replace markdown-it emoji names inside autolinks or link destinations"
    ).
