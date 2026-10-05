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
-module(markdown).
-moduledoc """
Public API for parsing markdown and compiling it to HTML or mdast terms.

Use `to_html/1` for default CommonMark-style HTML output,
`to_html_with_options/2` when parse or compile options need to be configured,
and `to_mdast/2` to compile the parsed events into an mdast syntax tree.
`parse/1` and `parse/2` expose the lower-level parser event stream for callers
that need to inspect or post-process markdown before compilation.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2024-12-03", modified => "2024-12-03"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_parser.hrl").

%% Public API
-export([
    parse/1,
    parse/2,
    to_html/1,
    to_html_with_options/2,
    to_mdast/2
]).

%% Internal API
-export([
    priv_dir/0
]).

%%%=============================================================================
%%% Public API functions
%%%=============================================================================

-doc """
Parse markdown with default options.

Returns the parser event stream and parse state, or an error message when an
enabled extension such as MDX reports a syntax error.
""".
-spec parse(MarkdownInput) -> Result when
    MarkdownInput :: binary(),
    Result :: {ok, {Events, ParseState}} | {error, Message},
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    ParseState :: markdown_parse_state:t(),
    Message :: markdown_message:t().
parse(MarkdownInput) when is_binary(MarkdownInput) ->
    parse(MarkdownInput, markdown_options:default()).

-doc """
Parse markdown with explicit options.

`Options` can be a `markdown_options:t()` record or any value accepted by
`markdown_options:new/1`. Only the parse portion of the options is used by the
parser.
""".
-spec parse(MarkdownInput, Options) -> Result when
    MarkdownInput :: binary(),
    Options :: markdown_options:t() | markdown_options:castable(),
    Result :: {ok, {Events, ParseState}} | {error, Message},
    Events :: markdown_vec:t(Event),
    Event :: markdown_event:t(),
    ParseState :: markdown_parse_state:t(),
    Message :: markdown_message:t().
parse(MarkdownInput, Options = #markdown_options{}) when is_binary(MarkdownInput) ->
    markdown_parser:parse(MarkdownInput, Options#markdown_options.parse);
parse(MarkdownInput, CastableOptions) when is_binary(MarkdownInput) ->
    Options = markdown_options:new(CastableOptions),
    parse(MarkdownInput, Options).

-doc """
Turn markdown into HTML.

Compiles markdown to HTML according to `CommonMark`.
Use [`to_html_with_options()`][] to configure how markdown is turned into
HTML.

## Examples

```erlang
{ok, <<"<h1>Hello, world!</h1>">>} =
    markdown:to_html(<<"# Hello, world!">>).
```
""".
-spec to_html(MarkdownInput) -> Result when
    MarkdownInput :: binary(),
    Result :: {ok, HtmlOutput} | {error, Message},
    HtmlOutput :: binary(),
    Message :: markdown_message:t().
to_html(MarkdownInput) when is_binary(MarkdownInput) ->
    to_html_with_options(MarkdownInput, markdown_options:default()).

-doc """
Turn markdown into HTML, with configuration.

## Errors

`to_html_with_options()` never errors with normal markdown because markdown
does not have syntax errors.
However, MDX does have syntax errors and can return `{error, Message}`.
When MDX is turned on, there are several errors that can occur with how
expressions, ESM, and JSX are written.

## Examples

```erlang
% Use GFM:
{ok, <<"<p><del>hi</del>hello!</p>">>} =
    markdown:to_html_with_options(
        <<"~hi~hello!">>,
        markdown_options:gfm()
    ),

% Live dangerously / trust the author:
DangerousOptions = markdown_options:default(#{
    compile => #{
        allow_dangerous_html => true,
        allow_dangerous_protocol => true
    }
}),
{ok, <<"<div>\n<h1>Hello, world!</h1>\n</div>">>} =
    markdown:to_html_with_options(
        <<"<div>\n\n# Hello, world!\n\n</div>">>,
        DangerousOptions
    ).
```
""".
-spec to_html_with_options(MarkdownInput, Options) -> Result when
    MarkdownInput :: binary(),
    Options :: markdown_options:t() | markdown_options:castable(),
    Result :: {ok, HtmlOutput} | {error, Message},
    HtmlOutput :: binary(),
    Message :: markdown_message:t().
to_html_with_options(MarkdownInput, Options = #markdown_options{}) when is_binary(MarkdownInput) ->
    case parse(MarkdownInput, Options) of
        {ok, {Events, ParseState}} ->
            Bytes = markdown_parse_state:bytes(ParseState),
            {ok, markdown_html:compile(Events, Bytes, Options#markdown_options.compile)};
        Error = {error, _Message} ->
            Error
    end;
to_html_with_options(MarkdownInput, CastableOptions) when is_binary(MarkdownInput) ->
    Options = markdown_options:new(CastableOptions),
    to_html_with_options(MarkdownInput, Options).

-doc """
Turn markdown into a syntax tree.

## Errors

`to_mdast()` never errors with normal markdown because markdown does not
have syntax errors.
However, MDX does have syntax errors and can return `{error, Message}`.
When MDX is turned on, there are several errors that can occur with how
JSX, expressions, or ESM are written.

## Examples

```erlang
{ok, Root} =
    markdown:to_mdast(
        <<"# Hey, *you*!">>,
        markdown_parse_options:default()
    ),
{some, RootChildren} = markdown_mdast_node:children(Root),
[Heading] = markdown_vec:to_list(RootChildren),
{some, HeadingChildren} = markdown_mdast_node:children(Heading),
3 = length(markdown_vec:to_list(HeadingChildren)).
```
""".
-spec to_mdast(MarkdownInput, ParseOptions) -> Result when
    MarkdownInput :: binary(),
    ParseOptions :: markdown_parse_options:t() | markdown_parse_options:castable(),
    Result :: {ok, Node} | {error, Message},
    Node :: markdown_mdast_node:t(),
    Message :: markdown_message:t().
to_mdast(MarkdownInput, ParseOptions = #markdown_parse_options{}) when is_binary(MarkdownInput) ->
    case markdown_parser:parse(MarkdownInput, ParseOptions) of
        {ok, {Events, ParseState}} ->
            Bytes = markdown_parse_state:bytes(ParseState),
            Extensions = ParseState#markdown_parse_state.options#markdown_parse_options.extensions,
            markdown_mdast:compile(Events, Bytes, Extensions);
        Error = {error, _Message} ->
            Error
    end;
to_mdast(MarkdownInput, CastableParseOptions) when is_binary(MarkdownInput) ->
    ParseOptions = markdown_parse_options:new(CastableParseOptions),
    to_mdast(MarkdownInput, ParseOptions).

%%%=============================================================================
%%% Internal API functions
%%%=============================================================================

-spec priv_dir() -> file:filename().
priv_dir() ->
    case code:priv_dir(?MODULE) of
        {error, bad_name} ->
            case code:which(?MODULE) of
                Filename when is_list(Filename) ->
                    filename:join([filename:dirname(Filename), "../priv"]);
                _ ->
                    "../priv"
            end;
        Dir ->
            Dir
    end.
