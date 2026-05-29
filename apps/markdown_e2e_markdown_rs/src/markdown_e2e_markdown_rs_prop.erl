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
-module(markdown_e2e_markdown_rs_prop).
-moduledoc """
Generated CommonMark comparisons against markdown-rs.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-28", modified => "2026-05-29"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% Properties
-export([
    prop_commonmark_html_matches/0
]).

%%%=============================================================================
%%% Properties
%%%=============================================================================

-doc """
Property that compares generated CommonMark documents with markdown-rs HTML.

Each case comes from `markdown_e2e_generators:commonmark_document/0`, is
rendered locally with `markdown:to_html/1`, and is rendered through the
markdown-rs adapter with `markdown_e2e_markdown_rs:to_html/1`. The resulting
HTML binaries must be equivalent according to `markdown_e2e_html:equivalent/2`.
Adapter errors such as a missing executable or non-zero exit status are treated
as property failures.
""".
-spec prop_commonmark_html_matches() -> proper:test().
prop_commonmark_html_matches() ->
    ?FORALL(Doc, markdown_e2e_generators:commonmark_document(), commonmark_html_matches(Doc)).

%%%=============================================================================
%%% Internal functions
%%%=============================================================================

-doc """
Renders one CommonMark document with both renderers and compares normalized HTML.

The Erlang renderer is expected to return `{ok, Html}` for generated documents.
When the markdown-rs adapter returns `{ok, MarkdownRsHtml}`, both binary HTML
fragments are compared with the local e2e equivalence helper. Any adapter
`{error, _Reason}` returns `false` so the PropEr case fails and can shrink to
the document that exposed the adapter problem.
""".
-spec commonmark_html_matches(binary()) -> boolean().
commonmark_html_matches(Doc) when is_binary(Doc) ->
    {ok, MarkdownHtml} = markdown:to_html(Doc),
    case markdown_e2e_markdown_rs:to_html(Doc) of
        {ok, MarkdownRsHtml} ->
            markdown_e2e_html:equivalent(MarkdownHtml, MarkdownRsHtml);
        {error, _Reason} ->
            false
    end.
