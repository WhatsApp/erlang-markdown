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
-module(markdown_extension_test_parser).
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
    mdast_hooks/1,
    parser_hooks/1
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
        markdown_extension_html:exit(?MODULE, flow_marker, fun html_flow_marker/1),
        markdown_extension_html:exit(?MODULE, text_marker, fun html_text_marker/1)
    ].

-spec id() -> Id when Id :: module().
id() ->
    ?MODULE.

-spec init(Options) -> Result when Options :: map(), Result :: markdown_extension:init_result().
init(Options) ->
    {ok, Options}.

-spec mdast_hooks(State) -> Hooks when
    State :: markdown_extension:state(),
    Hooks :: markdown_extension:mdast_hooks().
mdast_hooks(_State) ->
    [
        markdown_extension_mdast:exit(?MODULE, flow_marker, fun mdast_flow_marker/1),
        markdown_extension_mdast:exit(?MODULE, text_marker, fun mdast_text_marker/1)
    ].

-spec parser_hooks(State) -> Hooks when
    State :: markdown_extension:state(),
    Hooks :: markdown_extension:parser_hooks().
parser_hooks(_State) ->
    [
        markdown_extension_parser:flow(?MODULE, flow_marker, <<$%>>, fun markdown_extension_parser:consume_line/1),
        markdown_extension_parser:text(?MODULE, text_marker, <<$^>>, fun markdown_extension_parser:consume_marker/1)
    ].

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec html_flow_marker(Context) -> Result when
    Context :: markdown_extension_html:context(),
    Result :: markdown_extension_html:result().
html_flow_marker(Context) ->
    markdown_extension_html:append_safe_html(Context, <<"<div data-extension=\"flow\"></div>">>).

%% @private
-spec html_text_marker(Context) -> Result when
    Context :: markdown_extension_html:context(),
    Result :: markdown_extension_html:result().
html_text_marker(Context) ->
    markdown_extension_html:append_safe_html(Context, <<"<span data-extension=\"text\"></span>">>).

%% @private
-spec mdast_flow_marker(Context) -> Result when
    Context :: markdown_extension_mdast:context(),
    Result :: markdown_extension_mdast:result().
mdast_flow_marker(Context) ->
    markdown_extension_mdast:put_annotation(Context, #{flow_marker => true}).

%% @private
-spec mdast_text_marker(Context) -> Result when
    Context :: markdown_extension_mdast:context(),
    Result :: markdown_extension_mdast:result().
mdast_text_marker(Context) ->
    markdown_extension_mdast:put_annotation(Context, #{text_marker => true}).
