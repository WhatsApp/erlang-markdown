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
%%% @doc Shared MDX records for collected source and parser feedback.
%%% @end
%%% Created :  10 Oct 2025 by Andrew Bennett <potatosaladx@meta.com>
%%%-----------------------------------------------------------------------------
%%% % @format
%%% % @oncall whatsapp_clr
-ifndef(MARKDOWN_MDX_HRL).
-define(MARKDOWN_MDX_HRL, 1).

%% Result from collecting MDX source fragments out of tokenizer events.
-record(markdown_mdx_collect_result, {
    %% Concatenated MDX source text passed to the configured Erlang parser callback.
    value :: unicode:unicode_binary(),
    %% Relative-to-absolute byte offset mapping for fragments in `value`.
    stops :: markdown_vec:t(markdown_stop:t())
}).

%% Signal returned by an Erlang MDX ESM or expression parser callback.
-record(markdown_mdx_signal, {
    %% Parser feedback: success, syntax error, or incomplete input at EOF.
    inner :: markdown_mdx_signal:inner()
}).

-endif.
