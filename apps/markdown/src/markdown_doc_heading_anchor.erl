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
-module(markdown_doc_heading_anchor).
-moduledoc """
Heading anchors and fenced-code highlighting for generated documentation.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-24", modified => "2026-05-24"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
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
-define(section_heading_class, <<"section-heading">>).
-define(heading_anchor_class, <<"heading-anchor">>).
-define(heading_text_class, <<"heading-text">>).

%% Types
-type highlight_class() :: binary().
-type scan_token() :: tuple().
-type token_name() :: atom().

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
        markdown_extension_html:code_block(fun html_code_block/1),
        markdown_extension_html:heading(fun html_heading/1)
    ].

-spec id() -> Id when Id :: module().
id() ->
    ?MODULE.

-spec init(Options) -> Result when Options :: map(), Result :: markdown_extension:init_result().
init(Options) when map_size(Options) =:= 0 ->
    {ok, #{}};
init(_Options) ->
    {error, invalid_options}.

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

%% @private
-spec html_code_block(Context) -> Result when
    Context :: markdown_extension_html:code_context(),
    Result :: markdown_extension_html:code_result().
html_code_block(Context) ->
    case should_highlight(Context) of
        true ->
            highlight_code_block(Context);
        false ->
            pass
    end.

%% @private
-spec should_highlight(Context) -> boolean() when Context :: markdown_extension_html:code_context().
should_highlight(Context) ->
    markdown_extension_html:kind(Context) =:= code_fenced andalso
        supported_language(markdown_extension_html:language(Context)).

%% @private
-spec supported_language(Language) -> boolean() when Language :: markdown_option:t(binary()).
supported_language({some, Language}) ->
    case unicode:characters_to_list(Language) of
        LanguageString when is_list(LanguageString) ->
            case string:lowercase(string:trim(LanguageString)) of
                "erl" ->
                    true;
                "erlang" ->
                    true;
                _Other ->
                    false
            end;
        _Other ->
            false
    end;
supported_language(none) ->
    false.

%% @private
-spec highlight_code_block(Context) -> Result when
    Context :: markdown_extension_html:code_context(),
    Result :: markdown_extension_html:code_result().
highlight_code_block(Context) ->
    case default_code(Context) of
        {ok, Code} ->
            case scan(Code) of
                {ok, Tokens} ->
                    Highlighted = highlight_tokens(Tokens),
                    PreAttributes = markdown_extension_html:pre_attributes(Context),
                    Html =
                        <<"<pre", PreAttributes/bytes, "><code class=\"makeup erlang\" translate=\"no\">",
                            Highlighted/bytes, "</code></pre>">>,
                    markdown_extension_html:replace_code_block(Context, Html);
                error ->
                    pass
            end;
        error ->
            pass
    end.

%% @private
-spec default_code(Context) -> {ok, Code} | error when
    Context :: markdown_extension_html:code_context(),
    Code :: binary().
default_code(Context) ->
    DefaultHtml = markdown_extension_html:default_code_block_html(Context),
    case code_contents(DefaultHtml) of
        {ok, EncodedCode} ->
            {ok, trim_trailing_line_ending(html_unescape(EncodedCode))};
        error ->
            error
    end.

%% @private
-spec code_contents(Html) -> {ok, Code} | error when Html :: binary(), Code :: binary().
code_contents(Html) ->
    case binary:match(Html, <<"<code">>) of
        {CodeAt, _CodeSize} ->
            AfterCode = binary:part(Html, CodeAt, byte_size(Html) - CodeAt),
            case binary:match(AfterCode, <<">">>) of
                {OpenEnd, 1} ->
                    BodyAt = CodeAt + OpenEnd + 1,
                    BodyAndRest = binary:part(Html, BodyAt, byte_size(Html) - BodyAt),
                    case binary:match(BodyAndRest, <<"</code>">>) of
                        {CloseAt, _CloseSize} ->
                            {ok, binary:part(BodyAndRest, 0, CloseAt)};
                        nomatch ->
                            error
                    end;
                nomatch ->
                    error
            end;
        nomatch ->
            error
    end.

%% @private
-spec html_unescape(Encoded) -> Decoded when Encoded :: binary(), Decoded :: binary().
html_unescape(Encoded) ->
    Unescaped1 = binary:replace(Encoded, <<"&lt;">>, <<"<">>, [global]),
    Unescaped2 = binary:replace(Unescaped1, <<"&gt;">>, <<">">>, [global]),
    Unescaped3 = binary:replace(Unescaped2, <<"&quot;">>, <<"\"">>, [global]),
    Unescaped4 = binary:replace(Unescaped3, <<"&#39;">>, <<"'">>, [global]),
    binary:replace(Unescaped4, <<"&amp;">>, <<"&">>, [global]).

%% @private
-spec trim_trailing_line_ending(Code) -> Trimmed when Code :: binary(), Trimmed :: binary().
trim_trailing_line_ending(Code) ->
    case byte_size(Code) of
        0 ->
            Code;
        1 ->
            trim_final_byte(Code, 1);
        Size ->
            case binary:part(Code, Size - 2, 2) of
                <<"\r\n">> ->
                    binary:part(Code, 0, Size - 2);
                _Other ->
                    trim_final_byte(Code, Size)
            end
    end.

%% @private
-spec trim_final_byte(Code, Size) -> Trimmed when
    Code :: binary(),
    Size :: pos_integer(),
    Trimmed :: binary().
trim_final_byte(Code, Size) ->
    case binary:at(Code, Size - 1) of
        $\n ->
            binary:part(Code, 0, Size - 1);
        $\r ->
            binary:part(Code, 0, Size - 1);
        _Other ->
            Code
    end.

%% @private
-spec scan(Code) -> {ok, Tokens} | error when Code :: binary(), Tokens :: [scan_token()].
scan(Code) ->
    case code_string(Code) of
        {ok, Source} ->
            case erl_scan:string(Source, {1, 1}, [return_comments, return_white_spaces, text]) of
                {ok, Tokens, _EndLocation} ->
                    {ok, Tokens};
                _Other ->
                    error
            end;
        error ->
            error
    end.

%% @private
-spec code_string(Code) -> {ok, Source} | error when Code :: binary(), Source :: string().
code_string(Code) ->
    case unicode:characters_to_list(Code) of
        Source when is_list(Source) ->
            {ok, Source};
        _Other ->
            error
    end.

%% @private
-spec highlight_tokens(Tokens) -> Html when Tokens :: [scan_token()], Html :: binary().
highlight_tokens(Tokens) ->
    iolist_to_binary(lists:reverse(highlight_tokens(Tokens, none, []))).

%% @private
-spec highlight_tokens(Tokens, Previous, Acc) -> Acc when
    Tokens :: [scan_token()],
    Previous :: none | token_name(),
    Acc :: [iodata()].
highlight_tokens([Token | Rest], Previous1, Acc1) ->
    Class = token_class(Token, Previous1, Rest),
    Html = token_html(Class, token_text(Token)),
    Previous2 = next_previous(Token, Previous1),
    highlight_tokens(Rest, Previous2, [Html | Acc1]);
highlight_tokens([], _Previous, Acc) ->
    Acc.

%% @private
-spec token_class(Token, Previous, Rest) -> Class when
    Token :: scan_token(),
    Previous :: none | token_name(),
    Rest :: [scan_token()],
    Class :: highlight_class().
token_class(Token, Previous, Rest) ->
    case token_name(Token) of
        atom ->
            atom_class(Token, Previous, Rest);
        char ->
            <<"mi">>;
        comment ->
            <<"c">>;
        float ->
            <<"mf">>;
        integer ->
            <<"mi">>;
        string ->
            <<"s">>;
        var ->
            <<"n">>;
        white_space ->
            <<"w">>;
        Name ->
            token_class(Name)
    end.

%% @private
-spec token_class(Name) -> Class when Name :: token_name(), Class :: highlight_class().
token_class(Name) ->
    case keyword_token(Name) of
        true ->
            <<"k">>;
        false ->
            case operator_token(Name) of
                true ->
                    <<"o">>;
                false ->
                    <<"p">>
            end
    end.

%% @private
-spec atom_class(Token, Previous, Rest) -> Class when
    Token :: scan_token(),
    Previous :: none | token_name(),
    Rest :: [scan_token()],
    Class :: highlight_class().
atom_class(Token, Previous, Rest) ->
    Next = next_meaningful(Rest),
    case is_attribute_atom(Token, Previous, Next) of
        true ->
            <<"na">>;
        false ->
            atom_class(Previous, Next)
    end.

%% @private
-spec atom_class(Previous, Next) -> Class when
    Previous :: none | token_name(),
    Next :: none | token_name(),
    Class :: highlight_class().
atom_class(':', _Next) ->
    <<"nf">>;
atom_class(_Previous, ':') ->
    <<"nc">>;
atom_class(_Previous, '(') ->
    <<"nf">>;
atom_class(_Previous, _Next) ->
    <<"ss">>.

%% @private
-spec is_attribute_atom(Token, Previous, Next) -> boolean() when
    Token :: scan_token(),
    Previous :: none | token_name(),
    Next :: none | token_name().
is_attribute_atom(Token, '-', '(') ->
    token_column(Token) =:= 2;
is_attribute_atom(_Token, _Previous, _Next) ->
    false.

%% @private
-spec keyword_token(Name) -> boolean() when Name :: token_name().
keyword_token('after') -> true;
keyword_token('begin') -> true;
keyword_token('case') -> true;
keyword_token('catch') -> true;
keyword_token('else') -> true;
keyword_token('end') -> true;
keyword_token('fun') -> true;
keyword_token('if') -> true;
keyword_token('maybe') -> true;
keyword_token('of') -> true;
keyword_token('receive') -> true;
keyword_token('try') -> true;
keyword_token('when') -> true;
keyword_token(_Name) -> false.

%% @private
-spec operator_token(Name) -> boolean() when Name :: token_name().
operator_token('!') -> true;
operator_token('/=') -> true;
operator_token('=') -> true;
operator_token('=<') -> true;
operator_token('==') -> true;
operator_token('=:=') -> true;
operator_token('=/=') -> true;
operator_token('>') -> true;
operator_token('>=') -> true;
operator_token('?') -> true;
operator_token('and') -> true;
operator_token('andalso') -> true;
operator_token('band') -> true;
operator_token('bnot') -> true;
operator_token('bor') -> true;
operator_token('bsl') -> true;
operator_token('bsr') -> true;
operator_token('bxor') -> true;
operator_token('div') -> true;
operator_token('not') -> true;
operator_token('or') -> true;
operator_token('orelse') -> true;
operator_token('rem') -> true;
operator_token('xor') -> true;
operator_token(_Name) -> false.

%% @private
-spec token_html(Class, Text) -> Html when Class :: highlight_class(), Text :: binary(), Html :: iodata().
token_html(<<"p">>, <<".", Rest/bytes>>) when Rest =/= <<>> ->
    [span(<<"p">>, <<".">>), span(<<"w">>, Rest)];
token_html(Class, Text) ->
    span(Class, Text).

%% @private
-spec span(Class, Text) -> Html when Class :: highlight_class(), Text :: binary(), Html :: binary().
span(Class, Text) ->
    Escaped = markdown_util_encode:encode(Text, true),
    <<"<span class=\"", Class/bytes, "\">", Escaped/bytes, "</span>">>.

%% @private
-spec next_previous(Token, Previous) -> Previous2 when
    Token :: scan_token(),
    Previous :: none | token_name(),
    Previous2 :: none | token_name().
next_previous(Token, Previous) ->
    case token_name(Token) of
        comment ->
            Previous;
        white_space ->
            Previous;
        Name ->
            Name
    end.

%% @private
-spec next_meaningful(Tokens) -> Next when Tokens :: [scan_token()], Next :: none | token_name().
next_meaningful([Token | Rest]) ->
    case token_name(Token) of
        comment ->
            next_meaningful(Rest);
        white_space ->
            next_meaningful(Rest);
        Name ->
            Name
    end;
next_meaningful([]) ->
    none.

%% @private
-spec token_name(Token) -> Name when Token :: scan_token(), Name :: token_name().
token_name(Token) ->
    element(1, Token).

%% @private
-spec token_text(Token) -> Text when Token :: scan_token(), Text :: binary().
token_text(Token) ->
    case erl_anno:text(element(2, Token)) of
        undefined ->
            atom_to_binary(token_name(Token), utf8);
        Text ->
            text_binary(Text)
    end.

%% @private
-spec token_column(Token) -> Column when Token :: scan_token(), Column :: pos_integer().
token_column(Token) ->
    case erl_anno:location(element(2, Token)) of
        {_Line, Column} when is_integer(Column), Column > 0 ->
            Column;
        _Other ->
            1
    end.

%% @private
-spec text_binary(Text) -> Binary when Text :: unicode:chardata(), Binary :: binary().
text_binary(Text) ->
    case unicode:characters_to_binary(Text) of
        Binary when is_binary(Binary) ->
            Binary;
        {error, Encoded, _Rest} ->
            iolist_to_binary(Encoded);
        {incomplete, Encoded, _Rest} ->
            iolist_to_binary(Encoded)
    end.

%% @private
-spec html_heading(Context) -> Result when
    Context :: markdown_extension_html:heading_context(),
    Result :: markdown_extension_html:heading_result().
html_heading(Context1) ->
    case heading_id(Context1) of
        {some, Id, Context2} ->
            add_heading_anchor(Context2, Id);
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
-spec add_heading_anchor(Context, Id) -> Result when
    Context :: markdown_extension_html:heading_context(),
    Id :: binary(),
    Result :: markdown_extension_html:heading_result().
add_heading_anchor(Context, Id) ->
    Rank = erlang:integer_to_binary(markdown_extension_html:heading_rank(Context)),
    Attributes = anchored_attributes(markdown_extension_html:heading_attributes(Context), Id),
    Content = markdown_extension_html:heading_content(Context),
    Html =
        <<"<h", Rank/bytes, Attributes/bytes, "><a href=\"#", Id/bytes, "\" class=\"", ?heading_anchor_class/bytes,
            "\" aria-label=\"Link to this section\"><span aria-hidden=\"true\">#</span></a>", "<span class=\"",
            ?heading_text_class/bytes, "\">", Content/bytes, "</span></h", Rank/bytes, ">">>,
    markdown_extension_html:replace_heading(Context, Html).

%% @private
-spec anchored_attributes(Attributes, Id) -> AnchoredAttributes when
    Attributes :: binary(), Id :: binary(), AnchoredAttributes :: binary().
anchored_attributes(Attributes1, Id) ->
    Class = section_class(attribute_value(<<"class">>, Attributes1)),
    Attributes2 = remove_attribute(<<"id">>, remove_attribute(<<"class">>, Attributes1)),
    <<" id=\"", Id/bytes, "\" class=\"", Class/bytes, "\"", Attributes2/bytes>>.

%% @private
-spec section_class(markdown_option:t(binary())) -> Class when Class :: binary().
section_class(none) ->
    ?section_heading_class;
section_class({some, Existing}) ->
    <<Existing/bytes, " ", ?section_heading_class/bytes>>.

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
