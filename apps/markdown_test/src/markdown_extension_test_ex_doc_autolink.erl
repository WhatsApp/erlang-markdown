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
-module(markdown_extension_test_ex_doc_autolink).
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

%% Types
-type link() :: {unicode:unicode_binary(), unicode:unicode_binary()}.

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
        markdown_extension_html:exit(?MODULE, code_autolink, fun html_code_autolink/1),
        markdown_extension_html:link_destination(fun html_link_destination/1)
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
        markdown_extension_parser:text(?MODULE, code_autolink, <<"`">>, fun parse_code_autolink/1)
    ].

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec code_span_content(Source) -> Content when
    Source :: binary(),
    Content :: unicode:unicode_binary().
code_span_content(Source) when byte_size(Source) >= 2 ->
    Size = byte_size(Source) - 2,
    <<"`", Content:Size/binary, "`">> = Source,
    Content.

%% @private
-spec html_code_autolink(Context) -> Result when
    Context :: markdown_extension_html:context(),
    Result :: markdown_extension_html:result().
html_code_autolink(Context1) ->
    Content = code_span_content(markdown_extension_html:source(Context1)),
    {Href, Label} = autolink(Content),
    {ok, Context2} =
        markdown_extension_html:append_safe_html(Context1, <<"<a href=\"", Href/bytes, "\"><code class=\"inline\">">>),
    {ok, Context3} = markdown_extension_html:append_text(Context2, Label),
    markdown_extension_html:append_safe_html(Context3, <<"</code></a>">>).

%% @private
-spec autolink(Content) -> Link when
    Content :: unicode:unicode_binary(),
    Link :: link().
autolink(<<"String">>) ->
    {<<"https://hexdocs.pm/elixir/String.html">>, <<"String">>};
autolink(<<"String.at/2">>) ->
    {<<"https://hexdocs.pm/elixir/String.html#at/2">>, <<"String.at/2">>};
autolink(<<"String.upcase/2">>) ->
    {<<"https://hexdocs.pm/elixir/String.html#upcase/2">>, <<"String.upcase/2">>};
autolink(<<":lists.all/2">>) ->
    {<<"https://www.erlang.org/doc/apps/stdlib/lists.html#all/2">>, <<":lists.all/2">>};
autolink(<<"//2">>) ->
    {<<"https://hexdocs.pm/elixir/Kernel.html#//2">>, <<"//2">>};
autolink(<<"c:GenServer.handle_call/3">>) ->
    {<<"https://hexdocs.pm/elixir/GenServer.html#c:handle_call/3">>, <<"GenServer.handle_call/3">>};
autolink(<<"t:Calendar.date/0">>) ->
    {<<"https://hexdocs.pm/elixir/Calendar.html#t:date/0">>, <<"Calendar.date/0">>}.

%% @private
-spec code_link_destination_content(Destination) -> OptionContent when
    Destination :: binary(),
    OptionContent :: markdown_types:option(unicode:unicode_binary()).
code_link_destination_content(Destination) when byte_size(Destination) >= 2 ->
    LastIndex = byte_size(Destination) - 1,
    case {binary:first(Destination), binary:at(Destination, LastIndex)} of
        {$`, $`} ->
            Size = byte_size(Destination) - 2,
            <<"`", Content:Size/bytes, "`">> = Destination,
            {some, Content};
        _ ->
            none
    end;
code_link_destination_content(_Destination) ->
    none.

%% @private
-spec html_link_destination(Context) -> Result when
    Context :: markdown_extension_html:destination_context(),
    Result :: markdown_extension_html:destination_result().
html_link_destination(Context1) ->
    case code_link_destination_content(markdown_extension_html:destination(Context1)) of
        {some, Content} ->
            case maybe_link(Content) of
                {some, {Href, _Label}} ->
                    markdown_extension_html:replace_destination(Context1, Href);
                none ->
                    pass
            end;
        none ->
            pass
    end.

%% @private
-spec parse_code_autolink(Context) -> Result when
    Context :: markdown_extension_parser:context(),
    Result :: markdown_extension_parser:result().
parse_code_autolink(Context1) ->
    case markdown_extension_parser:remaining(Context1) of
        <<"`", Rest/bytes>> ->
            parse_code_autolink_rest(Context1, Rest);
        _ ->
            none
    end.

%% @private
-spec parse_code_autolink_rest(Context, Rest) -> Result when
    Context :: markdown_extension_parser:context(),
    Rest :: binary(),
    Result :: markdown_extension_parser:result().
parse_code_autolink_rest(Context1, Rest) ->
    case binary:match(Rest, <<"`">>) of
        {Pos, 1} when Pos > 0 ->
            Content = binary:part(Rest, 0, Pos),
            case maybe_link(Content) of
                {some, _Link} ->
                    {ok, Context2} = markdown_extension_parser:enter(Context1),
                    {ok, Context3} = markdown_extension_parser:consume_bytes(Context2, <<"`">>),
                    {ok, Context4} = markdown_extension_parser:consume_bytes(Context3, Content),
                    {ok, Context5} = markdown_extension_parser:consume_bytes(Context4, <<"`">>),
                    markdown_extension_parser:exit(Context5);
                none ->
                    none
            end;
        _ ->
            none
    end.

%% @private
-spec maybe_link(Content) -> OptionLink when
    Content :: unicode:unicode_binary(),
    OptionLink :: markdown_types:option(link()).
maybe_link(<<"String">>) ->
    {some, autolink(<<"String">>)};
maybe_link(<<"String.at/2">>) ->
    {some, autolink(<<"String.at/2">>)};
maybe_link(<<"String.upcase/2">>) ->
    {some, autolink(<<"String.upcase/2">>)};
maybe_link(<<":lists.all/2">>) ->
    {some, autolink(<<":lists.all/2">>)};
maybe_link(<<"//2">>) ->
    {some, autolink(<<"//2">>)};
maybe_link(<<"c:GenServer.handle_call/3">>) ->
    {some, autolink(<<"c:GenServer.handle_call/3">>)};
maybe_link(<<"t:Calendar.date/0">>) ->
    {some, autolink(<<"t:Calendar.date/0">>)};
maybe_link(_Content) ->
    none.
