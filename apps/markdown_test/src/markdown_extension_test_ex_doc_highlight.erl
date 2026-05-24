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
-module(markdown_extension_test_ex_doc_highlight).
-moduledoc false.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").
-behaviour(markdown_extension).

%% API
-export([
    constructs/1,
    html_hooks/1,
    id/0,
    init/1
]).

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
        markdown_extension_html:code_block(fun html_code_block/1)
    ].

-spec id() -> Id when Id :: module().
id() ->
    ?MODULE.

-spec init(Options) -> Result when Options :: map(), Result :: markdown_extension:init_result().
init(Options) ->
    {ok, Options}.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec html_code_block(Context) -> Result when
    Context :: markdown_extension_html:code_context(),
    Result :: markdown_extension_html:code_result().
html_code_block(Context1) ->
    Code = markdown_extension_html:code(Context1),
    Language = language(Context1, Code),
    PreAttributes = markdown_extension_html:pre_attributes(Context1),
    Highlighted = highlight(Language, Code),
    FinalLineEnding = final_line_ending(markdown_extension_html:default_code_block_html(Context1)),
    Html = <<
        "<pre",
        PreAttributes/bytes,
        "><code class=\"makeup ",
        Language/bytes,
        "\" translate=\"no\">",
        Highlighted/bytes,
        "</code></pre>",
        FinalLineEnding/bytes
    >>,
    markdown_extension_html:replace_code_block(Context1, Html).

%% @private
-spec final_line_ending(Html) -> LineEnding when Html :: binary(), LineEnding :: binary().
final_line_ending(Html) when byte_size(Html) >= 2 ->
    Size = byte_size(Html),
    case binary:part(Html, Size - 2, 2) of
        <<"\r\n">> ->
            <<"\r\n">>;
        _ ->
            final_line_ending1(Html)
    end;
final_line_ending(Html) ->
    final_line_ending1(Html).

%% @private
-spec final_line_ending1(Html) -> LineEnding when Html :: binary(), LineEnding :: binary().
final_line_ending1(<<>>) ->
    <<>>;
final_line_ending1(Html) ->
    case binary:last(Html) of
        $\n ->
            <<"\n">>;
        $\r ->
            <<"\r">>;
        _ ->
            <<>>
    end.

%% @private
-spec highlight(Language, Code) -> Html when
    Language :: binary(),
    Code :: binary(),
    Html :: binary().
highlight(Language, Code) ->
    EncodedCode = markdown_util_encode:encode(Code, true),
    <<"<span data-language=\"", Language/bytes, "\">", EncodedCode/bytes, "</span>">>.

%% @private
-spec language(Context, Code) -> Language when
    Context :: markdown_extension_html:code_context(),
    Code :: binary(),
    Language :: binary().
language(Context, Code) ->
    case markdown_extension_html:language(Context) of
        {some, Language} ->
            Language;
        none ->
            default_language(Code)
    end.

%% @private
-spec default_language(Code) -> Language when Code :: binary(), Language :: binary().
default_language(<<"$ ", _Rest/bytes>>) ->
    <<"shell">>;
default_language(_Code) ->
    <<"elixir">>.
