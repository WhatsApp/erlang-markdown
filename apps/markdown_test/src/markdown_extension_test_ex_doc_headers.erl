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
-module(markdown_extension_test_ex_doc_headers).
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
        markdown_extension_html:heading(fun html_heading/1)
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
-spec html_heading(Context) -> Result when
    Context :: markdown_extension_html:heading_context(),
    Result :: markdown_extension_html:heading_result().
html_heading(Context1) ->
    case should_add_id(Context1) of
        true ->
            add_id(Context1);
        false ->
            pass
    end.

%% @private
-spec should_add_id(Context) -> boolean() when Context :: markdown_extension_html:heading_context().
should_add_id(Context) ->
    Rank = markdown_extension_html:heading_rank(Context),
    Attributes = markdown_extension_html:heading_attributes(Context),
    (Rank =:= 2 orelse Rank =:= 3) andalso not has_id(Attributes).

%% @private
-spec add_id(Context) -> Result when
    Context :: markdown_extension_html:heading_context(),
    Result :: markdown_extension_html:heading_result().
add_id(Context1) ->
    BaseId = text_to_id(markdown_extension_html:heading_text(Context1)),
    case BaseId of
        <<>> ->
            pass;
        _ ->
            Seen1 = markdown_extension_html:get_state(Context1, ?MODULE, #{}),
            Count = maps:get(BaseId, Seen1, 0),
            Seen2 = maps:put(BaseId, Count + 1, Seen1),
            Id = with_suffix(BaseId, Count),
            {ok, Context2} = markdown_extension_html:put_state(Context1, ?MODULE, Seen2),
            Rank = erlang:integer_to_binary(markdown_extension_html:heading_rank(Context2)),
            Attributes = markdown_extension_html:heading_attributes(Context2),
            Content = markdown_extension_html:heading_content(Context2),
            Html =
                <<"<h", Rank/bytes, " id=\"", Id/bytes, "\"", Attributes/bytes, ">", Content/bytes, "</h", Rank/bytes,
                    ">">>,
            markdown_extension_html:replace_heading(Context2, Html)
    end.

%% @private
-spec has_id(Attributes) -> boolean() when Attributes :: binary().
has_id(Attributes) ->
    binary:match(Attributes, <<" id=\"">>) =/= nomatch.

%% @private
-spec text_to_id(Text) -> Id when Text :: unicode:unicode_binary(), Id :: binary().
text_to_id(Text) ->
    WithoutDecimalRefs = re:replace(Text, <<"&#\\d+;">>, <<>>, [global, unicode, {return, binary}]),
    WithoutNamedRefs = re:replace(WithoutDecimalRefs, <<"&[A-Za-z0-9]+;">>, <<>>, [
        global,
        unicode,
        {return, binary}
    ]),
    Dashed = re:replace(WithoutNamedRefs, <<"\\W+">>, <<"-">>, [global, unicode, ucp, {return, binary}]),
    string:lowercase(string:trim(Dashed, both, "-")).

%% @private
-spec with_suffix(BaseId, Count) -> Id when BaseId :: binary(), Count :: non_neg_integer(), Id :: binary().
with_suffix(BaseId, 0) ->
    BaseId;
with_suffix(BaseId, Count) ->
    <<BaseId/bytes, "-", (erlang:integer_to_binary(Count))/bytes>>.
