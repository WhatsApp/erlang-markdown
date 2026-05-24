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
-module(markdown_extension_test_emoji).
-moduledoc false.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").
-behaviour(markdown_extension).

%% API
-export([
    constructs/1,
    html_hooks/1,
    id/0,
    init/1,
    parser_hooks/1
]).

%% Macros
-define(emoji_blush, <<16#1F60A/utf8>>).
-define(emoji_confused, <<16#1F615/utf8>>).
-define(emoji_joy, <<16#1F602/utf8>>).
-define(emoji_kissing_heart, <<16#1F618/utf8>>).
-define(emoji_laughing, <<16#1F606/utf8>>).
-define(emoji_smile, <<16#1F604/utf8>>).
-define(emoji_smiley, <<16#1F603/utf8>>).
-define(emoji_stuck_out_tongue, <<16#1F61B/utf8>>).

-spec constructs(State) -> Constructs when
    State :: markdown_extension:state(),
    Constructs :: markdown_extension:constructs().
constructs(_State) ->
    #{}.

-spec html_hooks(State) -> Hooks when
    State :: markdown_extension:state(),
    Hooks :: markdown_extension:html_hooks().
html_hooks(_State) ->
    [
        markdown_extension_html:exit(?MODULE, emoji, fun html_emoji/1)
    ].

-spec id() -> Id when Id :: module().
id() ->
    ?MODULE.

-spec init(Options) -> Result when Options :: map(), Result :: markdown_extension:init_result().
init(Options) ->
    {ok, Options}.

-spec parser_hooks(State) -> Hooks when
    State :: markdown_extension:state(),
    Hooks :: markdown_extension:parser_hooks().
parser_hooks(_State) ->
    [
        markdown_extension_parser:text(?MODULE, emoji, <<":">>, fun parse_emoji/1)
    ].

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec candidate_allowed(Context, Source) -> boolean() when
    Context :: markdown_extension_parser:context(),
    Source :: binary().
candidate_allowed(Context, Source) ->
    case is_shortcut(Source) of
        true ->
            shortcut_boundary_before(Context) andalso shortcut_boundary_after(Context, Source);
        false ->
            true
    end.

%% @private
-spec consume_emoji(Context, Source) -> Result when
    Context :: markdown_extension_parser:context(),
    Source :: binary(),
    Result :: markdown_extension_parser:result().
consume_emoji(Context1, Source) ->
    {ok, Context2} = markdown_extension_parser:enter(Context1),
    case markdown_extension_parser:consume_bytes(Context2, Source) of
        {ok, Context3} ->
            markdown_extension_parser:exit(Context3);
        none ->
            none
    end.

%% @private
-spec emoji(Source) -> OptionEmoji when
    Source :: binary(),
    OptionEmoji :: markdown_types:option(unicode:unicode_binary()).
emoji(<<":blush:">>) ->
    {some, ?emoji_blush};
emoji(<<":confused:">>) ->
    {some, ?emoji_confused};
emoji(<<":joy:">>) ->
    {some, ?emoji_joy};
emoji(<<":kissing_heart:">>) ->
    {some, ?emoji_kissing_heart};
emoji(<<":laughing:">>) ->
    {some, ?emoji_laughing};
emoji(<<":smile:">>) ->
    {some, ?emoji_smile};
emoji(<<":D">>) ->
    {some, ?emoji_smile};
emoji(<<":-D">>) ->
    {some, ?emoji_smile};
emoji(<<":smiley:">>) ->
    {some, ?emoji_smiley};
emoji(<<":)">>) ->
    {some, ?emoji_smiley};
emoji(<<":-)">>) ->
    {some, ?emoji_smiley};
emoji(<<":P">>) ->
    {some, ?emoji_stuck_out_tongue};
emoji(<<":-P">>) ->
    {some, ?emoji_stuck_out_tongue};
emoji(<<":/">>) ->
    {some, ?emoji_confused};
emoji(<<":-/">>) ->
    {some, ?emoji_confused};
emoji(_Source) ->
    none.

%% @private
-spec emoji_candidates() -> Candidates when Candidates :: [binary()].
emoji_candidates() ->
    [
        <<":kissing_heart:">>,
        <<":laughing:">>,
        <<":confused:">>,
        <<":smiley:">>,
        <<":smile:">>,
        <<":blush:">>,
        <<":joy:">>,
        <<":-D">>,
        <<":-)">>,
        <<":-/">>,
        <<":-P">>,
        <<":D">>,
        <<":)">>,
        <<":/">>,
        <<":P">>
    ].

%% @private
-spec html_emoji(Context) -> Result when
    Context :: markdown_extension_html:context(),
    Result :: markdown_extension_html:result().
html_emoji(Context) ->
    Source = markdown_extension_html:source(Context),
    case emoji(Source) of
        {some, Emoji} ->
            markdown_extension_html:append_text(Context, Emoji);
        none ->
            markdown_extension_html:append_text(Context, Source)
    end.

%% @private
-spec is_ascii_alphanumeric(Byte) -> boolean() when Byte :: byte().
is_ascii_alphanumeric(Byte) when Byte >= $0 andalso Byte =< $9 ->
    true;
is_ascii_alphanumeric(Byte) when Byte >= $A andalso Byte =< $Z ->
    true;
is_ascii_alphanumeric(Byte) when Byte >= $a andalso Byte =< $z ->
    true;
is_ascii_alphanumeric(_Byte) ->
    false.

%% @private
-spec is_boundary(Byte) -> boolean() when Byte :: byte().
is_boundary(Byte) ->
    not is_ascii_alphanumeric(Byte).

%% @private
-spec is_shortcut(Source) -> boolean() when Source :: binary().
is_shortcut(<<":D">>) ->
    true;
is_shortcut(<<":-D">>) ->
    true;
is_shortcut(<<":)">>) ->
    true;
is_shortcut(<<":-)">>) ->
    true;
is_shortcut(<<":P">>) ->
    true;
is_shortcut(<<":-P">>) ->
    true;
is_shortcut(<<":/">>) ->
    true;
is_shortcut(<<":-/">>) ->
    true;
is_shortcut(_Source) ->
    false.

%% @private
-spec match_emoji(Context) -> OptionSource when
    Context :: markdown_extension_parser:context(),
    OptionSource :: markdown_types:option(binary()).
match_emoji(Context) ->
    match_emoji(Context, emoji_candidates()).

%% @private
-spec match_emoji(Context, Candidates) -> OptionSource when
    Context :: markdown_extension_parser:context(),
    Candidates :: [binary()],
    OptionSource :: markdown_types:option(binary()).
match_emoji(_Context, []) ->
    none;
match_emoji(Context, [Source | Rest]) ->
    case markdown_extension_parser:starts_with(Context, Source) andalso candidate_allowed(Context, Source) of
        true ->
            {some, Source};
        false ->
            match_emoji(Context, Rest)
    end.

%% @private
-spec parse_emoji(Context) -> Result when
    Context :: markdown_extension_parser:context(),
    Result :: markdown_extension_parser:result().
parse_emoji(Context) ->
    case match_emoji(Context) of
        {some, Source} ->
            consume_emoji(Context, Source);
        none ->
            none
    end.

%% @private
-spec shortcut_boundary_after(Context, Source) -> boolean() when
    Context :: markdown_extension_parser:context(),
    Source :: binary().
shortcut_boundary_after(Context, Source) ->
    case markdown_extension_parser:peek(Context, byte_size(Source)) of
        {some, Byte} ->
            is_boundary(Byte);
        none ->
            true
    end.

%% @private
-spec shortcut_boundary_before(Context) -> boolean() when
    Context :: markdown_extension_parser:context().
shortcut_boundary_before(Context) ->
    case markdown_extension_parser:previous(Context) of
        {some, Byte} ->
            is_boundary(Byte);
        none ->
            true
    end.
