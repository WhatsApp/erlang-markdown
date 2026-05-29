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
%%% @doc
%%% Shared record definitions for the HTML compiler.
%%%
%%% The compile context combines the event stream (`markdown_vec:t/1`),
%%% source bytes (`binary()`), compile options, output buffers, and the
%%% per-handler state used while rendering HTML. Optional values use
%%% `markdown_option:t/1` with `none` or `{some, Value}`, byte indexes use
%%% `markdown_types:usize()`, and character-reference markers use `byte()`.
%%%
%%% Extension and GFM fields are Erlang API state used by
%%% `markdown_extension_html` and the HTML compiler modules; helper operations
%%% are exposed as module functions such as
%%% `markdown_html_compile_context:new/4`, `push/2`, and `resume/1`.
%%% @end
%%% Created :  04 Mar 2025 by Andrew Bennett <potatosaladx@meta.com>
%%%-----------------------------------------------------------------------------
%%% % @format
%%% % @oncall whatsapp_clr
-ifndef(MARKDOWN_HTML_HRL).
-define(MARKDOWN_HTML_HRL, 1).

%% Combined state used by the Erlang HTML compiler.
-record(markdown_html_compile_context, {
    %% Static info.
    %%% List of events.
    events :: markdown_vec:t(markdown_event:t()),
    %%% List of bytes.
    bytes :: binary(),
    %%% Cached list/list-item looseness inferred from events.
    list_looseness = none :: markdown_option:t(markdown_util_infer:list_looseness()),
    %%% Current list nesting depth.
    list_depth = 0 :: non_neg_integer(),
    %%% Configuration.
    options :: markdown_compile_options:t(),
    %% Fields used by handlers to track the things they need to track to
    %% compile markdown.
    %%% Rank of heading (atx).
    heading_atx_rank = none :: markdown_option:t(markdown_types:usize()),
    %%% Buffer of heading (atx) text.
    heading_atx_buffer = none :: markdown_option:t(binary()),
    %%% Rendered HTML attributes for heading (atx).
    heading_atx_attributes = <<>> :: binary(),
    %%% Buffer of heading (setext) text.
    heading_setext_buffer = none :: markdown_option:t(binary()),
    %%% Whether raw (flow) (code (fenced), math (flow)) or code (indented) contains data.
    raw_flow_seen_data = none :: markdown_option:t(boolean()),
    %%% Current raw flow/code kind.
    raw_flow_kind = none :: markdown_option:t(code_fenced | code_indented | math_flow),
    %%% Event index where the current raw flow/code block started.
    raw_flow_start_index = none :: markdown_option:t(markdown_types:usize()),
    %%% Unescaped source content of the current raw flow/code block.
    raw_flow_code = <<>> :: binary(),
    %%% Explicit language of the current fenced code block.
    raw_flow_language = none :: markdown_option:t(binary()),
    %%% Number of raw (flow) fences.
    raw_flow_fences_count = none :: markdown_option:t(markdown_types:usize()),
    %%% Whether we are in code (text).
    raw_text_inside = false :: boolean(),
    %%% Whether we are in image text.
    image_alt_inside = false :: boolean(),
    %%% Marker of character reference.
    character_reference_marker = none :: markdown_option:t(byte()),
    %%% Whether we are expecting the first list item marker.
    list_expect_first_marker = none :: markdown_option:t(boolean()),
    %%% Stack of media (link, image).
    media_stack = markdown_vec:new() :: markdown_vec:t(markdown_html_media:t()),
    %%% Stack of containers.
    tight_stack = markdown_vec:new() :: markdown_vec:t(boolean()),
    %%% List of link/image definitions.
    definitions = markdown_vec:new() :: markdown_vec:t(markdown_html_definition:t()),
    %%% GFM footnote definitions as `{Id, Html}` pairs.
    gfm_footnote_definitions = markdown_vec:new() :: markdown_vec:t({binary(), binary()}),
    %%% GFM footnote call order as `{Id, DefinitionIndex}` pairs.
    gfm_footnote_definition_calls = markdown_vec:new() :: markdown_vec:t({binary(), markdown_types:usize()}),
    %%% Stack of active GFM footnote definition ranges.
    gfm_footnote_definition_stack = markdown_vec:new() :: markdown_vec:t({
        markdown_types:usize(), markdown_types:usize()
    }),
    %%% Whether we are in a GFM table head.
    gfm_table_in_head = false :: boolean(),
    %%% Current GFM table alignment.
    gfm_table_align = none :: markdown_option:t(markdown_vec:t(markdown_align_kind:t())),
    %%% Current GFM table column.
    gfm_table_column = 0 :: markdown_types:usize(),
    %% Fields used to influence the current compilation.
    %%% Ignore the next line ending.
    slurp_one_line_ending = false :: boolean(),
    %%% Whether to encode HTML.
    encode_html = true :: boolean(),
    %% Configuration
    %%% Line ending to use.
    line_ending_default :: markdown_line_ending:t(),
    %%% Per-document state available to HTML hooks.
    extension_state = #{} :: #{dynamic() => dynamic()},
    %% Intermediate results.
    %%% Stack of buffers.
    buffers = markdown_vec:from_list([<<>>]) :: markdown_vec:t(binary()),
    %%% Current event index.
    index = 0 :: markdown_types:usize()
}).

%% Representation of a definition.
-record(markdown_html_definition, {
    %% Identifier.
    id :: binary(),
    %% The destination (url).
    %%
    %% Interpreted string content.
    destination :: markdown_option:t(binary()),
    %% The title.
    %%
    %% Interpreted string content.
    title :: markdown_option:t(binary())
}).

%% Link, image, or footnote call.
%% Resource or reference.
%% Reused for temporary definitions as well, in the first pass.
-record(markdown_html_media, {
    %% Whether this represents an image (`true`) or a link or definition
    %% (`false`).
    image :: boolean(),
    %% The text between the brackets (`x` in `![x]()` and `[x]()`).
    %%
    %% Not interpreted.
    label_id :: markdown_option:t(markdown_indices:t()),
    %% The result of interpreting the text between the brackets
    %% (`x` in `![x]()` and `[x]()`).
    %%
    %% When this is a link, it contains further text content and thus HTML
    %% tags.
    %% Otherwise, when an image, text content is also allowed, but resulting
    %% tags are ignored.
    label :: markdown_option:t(binary()),
    %% The string between the explicit brackets of the reference (`y` in
    %% `[x][y]`), as content.
    %%
    %% Not interpreted.
    reference_id :: markdown_option:t(markdown_indices:t()),
    %% The destination (url).
    %%
    %% Interpreted string content.
    destination :: markdown_option:t(binary()),
    %% The destination (url).
    %%
    %% Interpreted string content.
    title :: markdown_option:t(binary())
}).

-endif.
