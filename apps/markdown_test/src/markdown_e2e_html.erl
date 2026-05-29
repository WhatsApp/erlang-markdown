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
-module(markdown_e2e_html).
-moduledoc """
HTML fragment normalization helpers for external renderer comparisons.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

%% Public API
-export([
    equivalent/2,
    normalize_fragment/1
]).

%%%=============================================================================
%%% Public API
%%%=============================================================================

-doc """
Return whether two rendered HTML fragments are equivalent after normalization.

This is intended for end-to-end comparisons against external renderers, where
insignificant formatting differences in the fragment text should not fail the
test.
""".
-spec equivalent(Left, Right) -> boolean() when
    Left :: binary(),
    Right :: binary().
equivalent(Left, Right) when is_binary(Left) andalso is_binary(Right) ->
    normalize_fragment(Left) =:= normalize_fragment(Right).

-doc """
Normalize an HTML fragment for renderer comparison.

The normalization preserves the fragment structure while canonicalizing line
endings, whitespace between tags, default ordered-list type attributes, a final
newline before a closing code block, and leading or trailing fragment
whitespace.
""".
-spec normalize_fragment(Html) -> Html when Html :: binary().
normalize_fragment(Html) when is_binary(Html) ->
    trim(
        normalize_intertag_whitespace(
            normalize_terminal_code_newline(
                normalize_default_ordered_list_type(normalize_newlines(Html))
            )
        )
    ).

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-spec normalize_newlines(binary()) -> binary().
normalize_newlines(Html) ->
    Html1 = binary:replace(Html, <<"\r\n">>, <<"\n">>, [global]),
    binary:replace(Html1, <<"\r">>, <<"\n">>, [global]).

-spec normalize_intertag_whitespace(binary()) -> binary().
normalize_intertag_whitespace(Html) ->
    re:replace(Html, <<">\\s+<">>, <<"><">>, [global, {return, binary}]).

-spec normalize_default_ordered_list_type(binary()) -> binary().
normalize_default_ordered_list_type(Html) ->
    binary:replace(Html, <<"<ol type=\"1\">">>, <<"<ol>">>, [global]).

-spec normalize_terminal_code_newline(binary()) -> binary().
normalize_terminal_code_newline(Html) ->
    binary:replace(Html, <<"\n</code></pre>">>, <<"</code></pre>">>, [global]).

-spec trim(binary()) -> binary().
trim(Html) ->
    trim_right(trim_left(Html)).

-spec trim_left(binary()) -> binary().
trim_left(<<Char, Rest/bytes>>) when Char =:= $\s orelse Char =:= $\t orelse Char =:= $\n ->
    trim_left(Rest);
trim_left(Html) ->
    Html.

-spec trim_right(binary()) -> binary().
trim_right(Html) ->
    trim_right(Html, byte_size(Html)).

-spec trim_right(binary(), non_neg_integer()) -> binary().
trim_right(Html, Size) when Size > 0 ->
    case binary:at(Html, Size - 1) of
        Char when Char =:= $\s orelse Char =:= $\t orelse Char =:= $\n ->
            trim_right(Html, Size - 1);
        _Char ->
            binary:part(Html, 0, Size)
    end;
trim_right(_Html, 0) ->
    <<>>.
