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
-type state() :: #{
    deps := #{atom() => unicode:unicode_binary()},
    skip_code_autolink_to := [unicode:unicode_binary()]
}.

-spec constructs(State) -> Constructs when
    State :: markdown_extension:state(),
    Constructs :: markdown_extension:constructs().
constructs(_State) ->
    #{}.

-spec html_hooks(State) -> Hooks when
    State :: state(),
    Hooks :: markdown_extension:html_hooks().
html_hooks(State) ->
    [
        markdown_extension_html:exit(?MODULE, code_autolink, fun(Context) ->
            html_code_autolink(Context, State)
        end),
        markdown_extension_html:link_destination(fun(Context) ->
            html_link_destination(Context, State)
        end)
    ].

-spec id() -> Id when Id :: module().
id() ->
    ?MODULE.

-spec init(Options) -> Result when Options :: map(), Result :: markdown_extension:init_result().
init(Options) ->
    {ok, #{
        deps => maps:get(deps, Options, #{}),
        skip_code_autolink_to => maps:get(skip_code_autolink_to, Options, [])
    }}.

-spec parser_hooks(State) -> Hooks when
    State :: state(),
    Hooks :: markdown_extension:parser_hooks().
parser_hooks(State) ->
    [
        markdown_extension_parser:text(?MODULE, code_autolink, <<"`">>, fun(Context) ->
            parse_code_autolink(Context, State)
        end)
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
-spec html_code_autolink(Context, State) -> Result when
    Context :: markdown_extension_html:context(),
    State :: state(),
    Result :: markdown_extension_html:result().
html_code_autolink(Context1, State) ->
    Content = code_span_content(markdown_extension_html:source(Context1)),
    {Href, Label} = autolink(Content, State),
    {ok, Context2} =
        markdown_extension_html:append_safe_html(Context1, <<"<a href=\"", Href/bytes, "\"><code class=\"inline\">">>),
    {ok, Context3} = markdown_extension_html:append_text(Context2, Label),
    markdown_extension_html:append_safe_html(Context3, <<"</code></a>">>).

%% @private
-spec autolink(Content, State) -> Link when
    Content :: unicode:unicode_binary(),
    State :: state(),
    Link :: link().
autolink(<<"String">>, _State) ->
    {<<"https://hexdocs.pm/elixir/String.html">>, <<"String">>};
autolink(<<"String.at/2">>, _State) ->
    {<<"https://hexdocs.pm/elixir/String.html#at/2">>, <<"String.at/2">>};
autolink(<<"String.upcase/2">>, _State) ->
    {<<"https://hexdocs.pm/elixir/String.html#upcase/2">>, <<"String.upcase/2">>};
autolink(<<":lists.all/2">>, _State) ->
    {<<"https://www.erlang.org/doc/apps/stdlib/lists.html#all/2">>, <<":lists.all/2">>};
autolink(<<"//2">>, _State) ->
    {<<"https://hexdocs.pm/elixir/Kernel.html#//2">>, <<"//2">>};
autolink(<<"c:GenServer.handle_call/3">>, _State) ->
    {<<"https://hexdocs.pm/elixir/GenServer.html#c:handle_call/3">>, <<"GenServer.handle_call/3">>};
autolink(<<"t:Calendar.date/0">>, _State) ->
    {<<"https://hexdocs.pm/elixir/Calendar.html#t:date/0">>, <<"Calendar.date/0">>};
autolink(<<"mix compile.elixir">>, _State) ->
    {<<"https://hexdocs.pm/mix/Mix.Tasks.Compile.Elixir.html">>, <<"mix compile.elixir">>};
autolink(<<"mix help compile.elixir">>, _State) ->
    {<<"https://hexdocs.pm/mix/Mix.Tasks.Compile.Elixir.html">>, <<"mix help compile.elixir">>};
autolink(<<"mix help help">>, _State) ->
    {<<"https://hexdocs.pm/mix/Mix.Tasks.Help.html">>, <<"mix help help">>};
autolink(<<"EarmarkParser.as_ast/2">>, State) ->
    Base = dependency_url(earmark_parser, <<"https://hexdocs.pm/earmark_parser">>, State),
    {<<Base/bytes, "/EarmarkParser.html#as_ast/2">>, <<"EarmarkParser.as_ast/2">>};
autolink(<<"AutolinkTest.Hidden">>, _State) ->
    {<<"https://example.com/AutolinkTest.Hidden.html">>, <<"AutolinkTest.Hidden">>};
autolink(<<"AutolinkTest.Hidden.foo/1">>, _State) ->
    {<<"https://example.com/AutolinkTest.Hidden.html#foo/1">>, <<"AutolinkTest.Hidden.foo/1">>}.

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
-spec html_link_destination(Context, State) -> Result when
    Context :: markdown_extension_html:destination_context(),
    State :: state(),
    Result :: markdown_extension_html:destination_result().
html_link_destination(Context1, State) ->
    case code_link_destination_content(markdown_extension_html:destination(Context1)) of
        {some, Content} ->
            case maybe_link(Content, State) of
                {some, {Href, _Label}} ->
                    markdown_extension_html:replace_destination(Context1, Href);
                none ->
                    pass
            end;
        none ->
            pass
    end.

%% @private
-spec parse_code_autolink(Context, State) -> Result when
    Context :: markdown_extension_parser:context(),
    State :: state(),
    Result :: markdown_extension_parser:result().
parse_code_autolink(Context1, State) ->
    case markdown_extension_parser:remaining(Context1) of
        <<"`", Rest/bytes>> ->
            parse_code_autolink_rest(Context1, Rest, State);
        _ ->
            none
    end.

%% @private
-spec parse_code_autolink_rest(Context, Rest, State) -> Result when
    Context :: markdown_extension_parser:context(),
    Rest :: binary(),
    State :: state(),
    Result :: markdown_extension_parser:result().
parse_code_autolink_rest(Context1, Rest, State) ->
    case binary:match(Rest, <<"`">>) of
        {Pos, 1} when Pos > 0 ->
            Content = binary:part(Rest, 0, Pos),
            case maybe_link(Content, State) of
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
-spec maybe_link(Content, State) -> OptionLink when
    Content :: unicode:unicode_binary(),
    State :: state(),
    OptionLink :: markdown_types:option(link()).
maybe_link(Content, State) ->
    case lists:member(Content, maps:get(skip_code_autolink_to, State)) of
        true ->
            none;
        false ->
            maybe_link_content(Content, State)
    end.

%% @private
-spec maybe_link_content(Content, State) -> OptionLink when
    Content :: unicode:unicode_binary(),
    State :: state(),
    OptionLink :: markdown_types:option(link()).
maybe_link_content(<<"String">>, State) ->
    {some, autolink(<<"String">>, State)};
maybe_link_content(<<"String.at/2">>, State) ->
    {some, autolink(<<"String.at/2">>, State)};
maybe_link_content(<<"String.upcase/2">>, State) ->
    {some, autolink(<<"String.upcase/2">>, State)};
maybe_link_content(<<":lists.all/2">>, State) ->
    {some, autolink(<<":lists.all/2">>, State)};
maybe_link_content(<<"//2">>, State) ->
    {some, autolink(<<"//2">>, State)};
maybe_link_content(<<"c:GenServer.handle_call/3">>, State) ->
    {some, autolink(<<"c:GenServer.handle_call/3">>, State)};
maybe_link_content(<<"t:Calendar.date/0">>, State) ->
    {some, autolink(<<"t:Calendar.date/0">>, State)};
maybe_link_content(<<"mix compile.elixir">>, State) ->
    {some, autolink(<<"mix compile.elixir">>, State)};
maybe_link_content(<<"mix help compile.elixir">>, State) ->
    {some, autolink(<<"mix help compile.elixir">>, State)};
maybe_link_content(<<"mix help help">>, State) ->
    {some, autolink(<<"mix help help">>, State)};
maybe_link_content(<<"EarmarkParser.as_ast/2">>, State) ->
    {some, autolink(<<"EarmarkParser.as_ast/2">>, State)};
maybe_link_content(<<"AutolinkTest.Hidden">>, State) ->
    {some, autolink(<<"AutolinkTest.Hidden">>, State)};
maybe_link_content(<<"AutolinkTest.Hidden.foo/1">>, State) ->
    {some, autolink(<<"AutolinkTest.Hidden.foo/1">>, State)};
maybe_link_content(_Content, _State) ->
    none.

%% @private
-spec dependency_url(App, Default, State) -> Url when
    App :: atom(),
    Default :: unicode:unicode_binary(),
    State :: state(),
    Url :: unicode:unicode_binary().
dependency_url(App, Default, State) ->
    Deps = maps:get(deps, State),
    trim_trailing_slash(maps:get(App, Deps, Default)).

%% @private
-spec trim_trailing_slash(Url) -> Trimmed when
    Url :: unicode:unicode_binary(),
    Trimmed :: unicode:unicode_binary().
trim_trailing_slash(Url) when byte_size(Url) > 0 ->
    case binary:at(Url, byte_size(Url) - 1) of
        $/ ->
            binary:part(Url, 0, byte_size(Url) - 1);
        _ ->
            Url
    end;
trim_trailing_slash(Url) ->
    Url.
