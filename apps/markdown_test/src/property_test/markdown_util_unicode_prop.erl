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
-module(markdown_util_unicode_prop).
-moduledoc """
PropEr properties for `markdown_util_unicode`.

The ASCII classifier property verifies that `markdown_util_unicode` character
classifications (identifier start/continue, punctuation, whitespace) match
reference implementations for all 7-bit ASCII codepoints. The wrapper-split
property exercises the decomposition invariant: the general `is_id_start/1`
and `is_id_continue/1` predicates must equal the disjunction of their ASCII
and Unicode specialized variants.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-27", modified => "2026-05-27"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% Properties
-export([
    prop_ascii_classifier_contracts/0,
    prop_wrapper_split_contracts/0
]).

%%%=============================================================================
%%% Properties
%%%=============================================================================

-spec prop_ascii_classifier_contracts() -> proper:test().
prop_ascii_classifier_contracts() ->
    ?FORALL(Char, range(0, 127), ascii_classifier_contracts(Char)).

-spec prop_wrapper_split_contracts() -> proper:test().
prop_wrapper_split_contracts() ->
    ?FORALL(Char, bounded_codepoint(), wrapper_split_contracts(Char)).

%%%-----------------------------------------------------------------------------
%%% Internal functions
%%%-----------------------------------------------------------------------------

-spec bounded_codepoint() -> proper_types:type().
bounded_codepoint() ->
    range(-16, 16#110010).

-spec ascii_classifier_contracts(Value) -> boolean() when Value :: term().
ascii_classifier_contracts(Value) when is_integer(Value) ->
    markdown_util_unicode:is_id_start_ascii(Value) =:= expected_ascii_id_start(Value) andalso
        markdown_util_unicode:is_id_start(Value) =:= expected_ascii_id_start(Value) andalso
        markdown_util_unicode:is_id_start_unicode(Value) =:= false andalso
        markdown_util_unicode:is_id_continue_ascii(Value) =:= expected_ascii_id_continue(Value) andalso
        markdown_util_unicode:is_id_continue(Value) =:= expected_ascii_id_continue(Value) andalso
        markdown_util_unicode:is_id_continue_unicode(Value) =:= false andalso
        markdown_util_unicode:is_punctuation(Value) =:= expected_ascii_punctuation(Value) andalso
        markdown_util_unicode:is_whitespace(Value) =:= expected_ascii_whitespace(Value);
ascii_classifier_contracts(_Value) ->
    false.

-spec wrapper_split_contracts(Value) -> boolean() when Value :: term().
wrapper_split_contracts(Value) when is_integer(Value) ->
    markdown_util_unicode:is_id_start(Value) =:=
        (markdown_util_unicode:is_id_start_ascii(Value) orelse markdown_util_unicode:is_id_start_unicode(Value)) andalso
        markdown_util_unicode:is_id_continue(Value) =:=
            (markdown_util_unicode:is_id_continue_ascii(Value) orelse
                markdown_util_unicode:is_id_continue_unicode(Value));
wrapper_split_contracts(_Value) ->
    false.

-spec expected_ascii_id_start(Value) -> boolean() when Value :: integer().
expected_ascii_id_start(Value) ->
    (Value >= $A andalso Value =< $Z) orelse
        (Value >= $a andalso Value =< $z).

-spec expected_ascii_id_continue(Value) -> boolean() when Value :: integer().
expected_ascii_id_continue(Value) ->
    expected_ascii_id_start(Value) orelse
        (Value >= $0 andalso Value =< $9) orelse
        Value =:= $_.

-spec expected_ascii_punctuation(Value) -> boolean() when Value :: integer().
expected_ascii_punctuation(Value) ->
    (Value >= $! andalso Value =< $/) orelse
        (Value >= $: andalso Value =< $@) orelse
        (Value >= $[ andalso Value =< $`) orelse
        (Value >= ${ andalso Value =< $~).

-spec expected_ascii_whitespace(Value) -> boolean() when Value :: integer().
expected_ascii_whitespace($\s) ->
    true;
expected_ascii_whitespace(Value) when Value >= 16#09 andalso Value =< 16#0D ->
    true;
expected_ascii_whitespace(_Value) ->
    false.
