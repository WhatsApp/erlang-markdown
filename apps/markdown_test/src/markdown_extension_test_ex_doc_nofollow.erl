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
-module(markdown_extension_test_ex_doc_nofollow).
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

%%%=============================================================================
%%% API functions
%%%=============================================================================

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
        markdown_extension_html:link_attribute(fun html_link_attribute/1)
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
-spec html_link_attribute(Context) -> Result when
    Context :: markdown_extension_html:link_context(),
    Result :: markdown_extension_html:link_result().
html_link_attribute(Context1) ->
    Destination = markdown_extension_html:destination(Context1),
    case nofollow(Destination) of
        true ->
            Attributes1 = markdown_extension_html:link_attributes(Context1),
            Attributes2 = add_nofollow(Attributes1),
            markdown_extension_html:replace_link_attributes(Context1, Attributes2);
        false ->
            pass
    end.

%% @private
-spec add_nofollow(Attributes) -> Attributes when Attributes :: binary().
add_nofollow(Attributes) ->
    case binary:match(Attributes, <<" rel=">>) of
        nomatch ->
            <<Attributes/bytes, " rel=\"nofollow\"">>;
        _ ->
            Attributes
    end.

%% @private
-spec nofollow(Destination) -> boolean() when Destination :: binary().
nofollow(Destination) ->
    Lower = lower_ascii(Destination),
    case Lower of
        <<"http://", Rest/bytes>> ->
            not official_host(take_host(Rest));
        <<"https://", Rest/bytes>> ->
            not official_host(take_host(Rest));
        <<"http:", _Rest/bytes>> ->
            true;
        <<"https:", _Rest/bytes>> ->
            true;
        _ ->
            false
    end.

%% @private
-spec official_host(Host) -> boolean() when Host :: binary().
official_host(<<>>) ->
    false;
official_host(Host) ->
    lists:any(
        fun(Domain) ->
            Host =:= Domain orelse binary_ends_with(Host, <<".", Domain/bytes>>)
        end,
        [<<"hex.pm">>, <<"hexdocs.pm">>, <<"elixir-lang.org">>, <<"erlang.org">>]
    ).

%% @private
-spec take_host(Input) -> Host when Input :: binary(), Host :: binary().
take_host(Input) ->
    take_host(Input, <<>>).

%% @private
-spec take_host(Input, Acc) -> Host when Input :: binary(), Acc :: binary(), Host :: binary().
take_host(<<>>, Acc) ->
    Acc;
take_host(<<Byte, _Rest/bytes>>, Acc) when Byte =:= $/ orelse Byte =:= $? orelse Byte =:= $# orelse Byte =:= $: ->
    Acc;
take_host(<<Byte, Rest/bytes>>, Acc) ->
    take_host(Rest, <<Acc/bytes, Byte>>).

%% @private
-spec lower_ascii(Input) -> Output when Input :: binary(), Output :: binary().
lower_ascii(Input) ->
    lower_ascii(Input, <<>>).

%% @private
-spec lower_ascii(Input, Acc) -> Output when Input :: binary(), Acc :: binary(), Output :: binary().
lower_ascii(<<>>, Acc) ->
    Acc;
lower_ascii(<<Byte, Rest/bytes>>, Acc) when Byte >= $A andalso Byte =< $Z ->
    lower_ascii(Rest, <<Acc/bytes, (Byte + 32)>>);
lower_ascii(<<Byte, Rest/bytes>>, Acc) ->
    lower_ascii(Rest, <<Acc/bytes, Byte>>).

%% @private
-spec binary_ends_with(Input, Suffix) -> boolean() when Input :: binary(), Suffix :: binary().
binary_ends_with(Input, Suffix) when byte_size(Input) >= byte_size(Suffix) ->
    Start = byte_size(Input) - byte_size(Suffix),
    binary:part(Input, Start, byte_size(Suffix)) =:= Suffix;
binary_ends_with(_Input, _Suffix) ->
    false.
