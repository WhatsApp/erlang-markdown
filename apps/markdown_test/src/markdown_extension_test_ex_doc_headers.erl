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

%% Macros
-define(section_header_class_name, <<"section-heading">>).
-define(hover_link_class_name, <<"hover-link">>).
-define(heading_text_class_name, <<"text">>).
-define(link_icon_class_name, <<"ri-link-m">>).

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
    case heading_id(Context1) of
        {some, Id, Context2} ->
            add_fancy_anchor(Context2, Id);
        none ->
            pass
    end.

%% @private
-spec heading_id(Context) -> Result when
    Context :: markdown_extension_html:heading_context(),
    Result :: none | {some, Id :: binary(), Context :: markdown_extension_html:heading_context()}.
heading_id(Context1) ->
    Rank = markdown_extension_html:heading_rank(Context1),
    case Rank =:= 2 orelse Rank =:= 3 of
        true ->
            heading_id_for_rank(Context1);
        false ->
            none
    end.

%% @private
-spec heading_id_for_rank(Context) -> Result when
    Context :: markdown_extension_html:heading_context(),
    Result :: none | {some, Id :: binary(), Context :: markdown_extension_html:heading_context()}.
heading_id_for_rank(Context1) ->
    Attributes = markdown_extension_html:heading_attributes(Context1),
    case attribute_value(<<"id">>, Attributes) of
        {some, Id} ->
            {some, Id, Context1};
        none ->
            generated_heading_id(Context1)
    end.

%% @private
-spec generated_heading_id(Context) -> Result when
    Context :: markdown_extension_html:heading_context(),
    Result :: none | {some, Id :: binary(), Context :: markdown_extension_html:heading_context()}.
generated_heading_id(Context1) ->
    BaseId = text_to_id(markdown_extension_html:heading_text(Context1)),
    case BaseId of
        <<>> ->
            none;
        _ ->
            Seen1 = markdown_extension_html:get_state(Context1, ?MODULE, #{}),
            Count = maps:get(BaseId, Seen1, 0),
            Seen2 = maps:put(BaseId, Count + 1, Seen1),
            Id = with_suffix(BaseId, Count),
            {ok, Context2} = markdown_extension_html:put_state(Context1, ?MODULE, Seen2),
            {some, Id, Context2}
    end.

%% @private
-spec add_fancy_anchor(Context, Id) -> Result when
    Context :: markdown_extension_html:heading_context(),
    Id :: binary(),
    Result :: markdown_extension_html:heading_result().
add_fancy_anchor(Context, Id) ->
    Rank = erlang:integer_to_binary(markdown_extension_html:heading_rank(Context)),
    Attributes = fancy_attributes(markdown_extension_html:heading_attributes(Context), Id),
    Content = markdown_extension_html:heading_content(Context),
    Html =
        <<"<h", Rank/bytes, Attributes/bytes, "><a href=\"#", Id/bytes, "\" class=\"", ?hover_link_class_name/bytes,
            "\"><i class=\"", ?link_icon_class_name/bytes, "\" aria-hidden=\"true\"></i></a><span class=\"",
            ?heading_text_class_name/bytes, "\">", Content/bytes, "</span></h", Rank/bytes, ">">>,
    markdown_extension_html:replace_heading(Context, Html).

%% @private
-spec fancy_attributes(Attributes, Id) -> FancyAttributes when
    Attributes :: binary(), Id :: binary(), FancyAttributes :: binary().
fancy_attributes(Attributes1, Id) ->
    Class = section_class(attribute_value(<<"class">>, Attributes1)),
    Attributes2 = remove_attribute(<<"id">>, remove_attribute(<<"class">>, Attributes1)),
    <<" id=\"", Id/bytes, "\" class=\"", Class/bytes, "\"", Attributes2/bytes>>.

%% @private
-spec section_class(markdown_option:t(binary())) -> Class when Class :: binary().
section_class(none) ->
    ?section_header_class_name;
section_class({some, Existing}) ->
    <<Existing/bytes, " ", ?section_header_class_name/bytes>>.

%% @private
-spec attribute_value(Key, Attributes) -> Value when
    Key :: binary(), Attributes :: binary(), Value :: markdown_option:t(binary()).
attribute_value(Key, Attributes) ->
    Pattern = <<"\\s", Key/bytes, "=\"([^\"]*)\"">>,
    case re:run(Attributes, Pattern, [unicode, {capture, [1], binary}]) of
        {match, [Value]} ->
            {some, Value};
        nomatch ->
            none
    end.

%% @private
-spec remove_attribute(Key, Attributes) -> Attributes when Key :: binary(), Attributes :: binary().
remove_attribute(Key, Attributes) ->
    Pattern = <<"\\s", Key/bytes, "=\"[^\"]*\"">>,
    re:replace(Attributes, Pattern, <<>>, [global, unicode, {return, binary}]).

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
