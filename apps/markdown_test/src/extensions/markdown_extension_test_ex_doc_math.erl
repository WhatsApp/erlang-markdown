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
-module(markdown_extension_test_ex_doc_math).
-moduledoc """
ExDoc compatibility fixture for delimiter-preserving math text.

This test extension is intentionally narrow: it recognizes non-empty `$...$`
and `$$...$$` spans in text and emits their source text without parsing the
inner bytes as Markdown. Display-style `$$...$$` source is rewritten to the
newline form expected by ExDoc tests.

It is not a general-purpose math extension. It does not implement flow math,
matching fence lengths, marker adjacency checks, or math-specific HTML classes.
""".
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

-doc """
Leaves the core construct table unchanged; this fixture is registered through
parser and HTML hooks only.
""".
-spec constructs(State) -> Constructs when
    State :: markdown_extension:state(),
    Constructs :: markdown_extension:constructs().
constructs(_State) ->
    #{}.

-doc """
Registers the HTML hook that writes recognized math source back as text.
""".
-spec html_hooks(State) -> Hooks when
    State :: markdown_extension:state(),
    Hooks :: markdown_extension:html_hooks().
html_hooks(_State) ->
    [
        markdown_extension_html:exit(?MODULE, math, fun html_math/1)
    ].

-doc """
Returns the extension module identifier used by test options.
""".
-spec id() -> Id when Id :: module().
id() ->
    ?MODULE.

-doc """
Carries extension options through unchanged.
""".
-spec init(Options) -> Result when Options :: map(), Result :: markdown_extension:init_result().
init(Options) ->
    {ok, Options}.

-doc """
Registers a text parser hook for `$` so ExDoc fixture math is consumed before
inner Markdown can be interpreted.
""".
-spec parser_hooks(State) -> Hooks when
    State :: markdown_extension:state(),
    Hooks :: markdown_extension:parser_hooks().
parser_hooks(_State) ->
    [
        markdown_extension_parser:text(?MODULE, math, <<"$">>, fun parse_math/1)
    ].

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-doc """
Appends the delimiter-preserving math text for a recognized math event.
""".
-spec html_math(Context) -> Result when
    Context :: markdown_extension_html:context(),
    Result :: markdown_extension_html:result().
html_math(Context) ->
    Source = markdown_extension_html:source(Context),
    markdown_extension_html:append_text(Context, source_to_text(Source)).

-doc """
Consumes a text math span only when a matching non-empty closing delimiter is
present in the remaining source.
""".
-spec parse_math(Context) -> Result when
    Context :: markdown_extension_parser:context(),
    Result :: markdown_extension_parser:result().
parse_math(Context1) ->
    case math_source(markdown_extension_parser:remaining(Context1)) of
        {some, Source} ->
            {ok, Context2} = markdown_extension_parser:enter(Context1),
            {ok, Context3} = markdown_extension_parser:consume_bytes(Context2, Source),
            markdown_extension_parser:exit(Context3);
        none ->
            none
    end.

-doc """
Returns the first `$...$` or `$$...$$` source span from the current position.

The scan deliberately uses the first matching delimiter of the same spelling and
requires at least one byte of content between delimiters.
""".
-spec math_source(Remaining) -> Source when
    Remaining :: binary(),
    Source :: markdown_types:option(binary()).
math_source(<<"$$", Rest/bytes>> = Remaining) ->
    case binary:match(Rest, <<"$$">>) of
        {Pos, 2} when Pos > 0 ->
            Size = 2 + Pos + 2,
            <<Source:Size/bytes, _/bytes>> = Remaining,
            {some, Source};
        _ ->
            none
    end;
math_source(<<"$", Rest/bytes>> = Remaining) ->
    case binary:match(Rest, <<"$">>) of
        {Pos, 1} when Pos > 0 ->
            Size = 1 + Pos + 1,
            <<Source:Size/bytes, _/bytes>> = Remaining,
            {some, Source};
        _ ->
            none
    end;
math_source(_Remaining) ->
    none.

-doc """
Converts recognized math source to the text form expected by ExDoc fixtures.

Inline `$...$` source is preserved exactly. Display-style `$$...$$` source keeps
the delimiters but inserts line endings around the content.
""".
-spec source_to_text(Source) -> Text when
    Source :: binary(),
    Text :: binary().
source_to_text(<<"$$", _/bytes>> = Source) when byte_size(Source) >= 4 ->
    Size = byte_size(Source) - 4,
    <<"$$", Content:Size/bytes, "$$">> = Source,
    <<"$$\n", Content/bytes, "\n$$">>;
source_to_text(Source) ->
    Source.
