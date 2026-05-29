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
%%% Canonical record definitions for Erlang mdast trees.
%%%
%%% This include declares the parser-facing mdast node records, MDX helper
%%% records, reference metadata, parser-only JSX tag state, and compile context
%%% used by the `markdown_mdast_*` companion modules. Optional fields use
%%% `markdown_option:t(T)` (`none` or `{some, Value}`), child lists and other
%%% sequences use `markdown_vec:t(T)`, and textual payloads are `binary()`.
%%% @end
%%% Created :  04 Mar 2025 by Andrew Bennett <potatosaladx@meta.com>
%%%-----------------------------------------------------------------------------
%%% % @format
%%% % @oncall whatsapp_clr
-ifndef(MARKDOWN_MDAST_HRL).
-define(MARKDOWN_MDAST_HRL, 1).

%% MDX: attribute content.
%%
%% The inner value is built with `markdown_mdast_attribute_content:expression/1`
%% for `{...expr}` attributes or `markdown_mdast_attribute_content:property/1`
%% for named JSX properties.
-record(markdown_mdast_attribute_content, {
    inner :: markdown_mdast_attribute_content:inner()
}).

%% MDX: attribute value.
%%
%% The inner value is built with `markdown_mdast_attribute_value:expression/1`
%% for braced expression values or `markdown_mdast_attribute_value:literal/1`
%% for static binary values.
-record(markdown_mdast_attribute_value, {
    inner :: markdown_mdast_attribute_value:inner()
}).

-record(markdown_mdast_attribute_value_expression, {
    value :: binary(),
    stops :: markdown_vec:t(markdown_mdast_stop:t())
}).

%% HTML-compatible attribute attached to a mdast block node.
%%
%% These attributes are an Erlang extension hook used by HTML and mdast
%% extension code. They are not part of the upstream mdast node schema.
-record(markdown_mdast_attribute, {
    name :: binary(),
    value :: binary()
}).

%% Block quote.
%%
%% ```markdown
%% > | > a
%%     ^^^
%% ```
-record(markdown_mdast_blockquote, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

%% Break.
%%
%% ```markdown
%% > | a\
%%      ^
%%   | b
%% ```
-record(markdown_mdast_break, {
    %% Void.
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

%% Code (flow).
%%
%% ```markdown
%% > | ~~~
%%     ^^^
%% > | a
%%     ^
%% > | ~~~
%%     ^^^
%% ```
-record(markdown_mdast_code, {
    %% Text.
    %%% Content model.
    value :: binary(),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Extra.
    %%% The language of computer code being marked up.
    lang :: markdown_option:t(binary()),
    %%% Custom info relating to the node.
    meta :: markdown_option:t(binary())
}).

%% Context used to compile markdown events into mdast nodes.
%%
%% This Erlang-only record is internal state for `markdown_mdast_compile_context`
%% and the mdast event handlers. It keeps the immutable input events and source
%% bytes, extension registry, inferred list metadata, parser flags, JSX tag
%% matching state, media-reference stack, tree buffers, and current event index.
-record(markdown_mdast_compile_context, {
    %% Static info.
    %%% List of events.
    events :: markdown_vec:t(markdown_event:t()),
    %%% List of bytes.
    bytes :: binary(),
    %%% Cached list/list-item looseness inferred from events.
    list_looseness = none :: markdown_option:t(markdown_util_infer:list_looseness()),
    %%% Current list nesting depth.
    list_depth = 0 :: non_neg_integer(),
    %%% Registered extensions.
    extensions = markdown_extension_registry:default() :: markdown_extension_registry:t(),
    %% Fields used by handlers to track the things they need to track to
    %% compile markdown.
    character_reference_marker = 0 :: byte(),
    gfm_table_inside = false :: boolean(),
    hard_break_after = false :: boolean(),
    heading_setext_text_after = false :: boolean(),
    jsx_tag_stack = markdown_vec:new() :: markdown_vec:t(markdown_mdast_jsx_tag:t()),
    jsx_tag = none :: markdown_option:t(markdown_mdast_jsx_tag:t()),
    media_reference_stack = markdown_vec:new() :: markdown_vec:t(markdown_mdast_reference:t()),
    raw_flow_fence_seen = false :: boolean(),
    %% Intermediate results.
    %%% Primary tree and buffers.
    trees :: markdown_vec:t({
        markdown_mdast_node:t(), markdown_vec:t(markdown_types:usize()), markdown_vec:t(markdown_types:usize())
    }),
    %%% Current event index.
    index = 0 :: markdown_types:usize()
}).

%% Definition.
%%
%% ```markdown
%% > | [a]: b
%%     ^^^^^^
%% ```
-record(markdown_mdast_definition, {
    %% Void.
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Resource.
    %%% URL to the referenced resource.
    url :: binary(),
    %%% Advisory info for the resource, such as something that would be
    %%% appropriate for a tooltip.
    title :: markdown_option:t(binary()),
    %% Association.
    %%% Value that can match another node.
    %%% `identifier` is a source value: character escapes and character references
    %%% are *not* parsed.
    %%% Its value must be normalized.
    identifier :: binary(),
    %%% `label` is a string value: it works just like `title` on a link or a
    %%% `lang` on code: character escapes and character references are parsed.
    %%%
    %%% To normalize a value, collapse markdown whitespace (`[\t\n\r ]+`) to a
    %%% space, trim the optional initial and/or final space, and perform
    %%% case-folding.
    label :: markdown_option:t(binary())
}).

%% GFM: delete.
%%
%% ```markdown
%% > | ~~a~~
%%     ^^^^^
%% ```
-record(markdown_mdast_delete, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

%% Emphasis.
%%
%% ```markdown
%% > | *a*
%%     ^^^
%% ```
-record(markdown_mdast_emphasis, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

%% GFM: footnote definition.
%%
%% ```markdown
%% > | [^a]: b
%%     ^^^^^^^
%% ```
-record(markdown_mdast_footnote_definition, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Association.
    %%% Value that can match another node.
    %%% `identifier` is a source value: character escapes and character references
    %%% are *not* parsed.
    %%% Its value must be normalized.
    identifier :: binary(),
    %%% `label` is a string value: it works just like `title` on a link or a
    %%% `lang` on code: character escapes and character references are parsed.
    %%%
    %%% To normalize a value, collapse markdown whitespace (`[\t\n\r ]+`) to a
    %%% space, trim the optional initial and/or final space, and perform
    %%% case-folding.
    label :: markdown_option:t(binary())
}).

%% GFM: footnote reference.
%%
%% ```markdown
%% > | [^a]
%%     ^^^^
%% ```
-record(markdown_mdast_footnote_reference, {
    %% Void.
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Association.
    %%% Value that can match another node.
    %%% `identifier` is a source value: character escapes and character references
    %%% are *not* parsed.
    %%% Its value must be normalized.
    identifier :: binary(),
    %%% `label` is a string value: it works just like `title` on a link or a
    %%% `lang` on code: character escapes and character references are parsed.
    %%%
    %%% To normalize a value, collapse markdown whitespace (`[\t\n\r ]+`) to a
    %%% space, trim the optional initial and/or final space, and perform
    %%% case-folding.
    label :: markdown_option:t(binary())
}).

%% Heading.
%%
%% ```markdown
%% > | # a
%%     ^^^
%% ```
-record(markdown_mdast_heading, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Extra.
    %%% Rank (between `1` and `6`, both including).
    depth :: markdown_types:u8()
}).

%% Html (flow or phrasing).
%%
%% ```markdown
%% > | <a>
%%     ^^^
%% ```
-record(markdown_mdast_html, {
    %% Text.
    %%% Content model.
    value :: binary(),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

%% Image.
%%
%% ```markdown
%% > | ![a](b)
%%     ^^^^^^^
%% ```
-record(markdown_mdast_image, {
    %% Void.
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Alternative.
    %%% Equivalent content for environments that cannot represent the node as
    %%% intended.
    alt :: binary(),
    %% Resource.
    %%% URL to the referenced resource.
    url :: binary(),
    %%% Advisory info for the resource, such as something that would be
    %%% appropriate for a tooltip.
    title :: markdown_option:t(binary())
}).

%% Image reference.
%%
%% ```markdown
%% > | ![a]
%%     ^^^^
%% ```
-record(markdown_mdast_image_reference, {
    %% Void.
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Alternative.
    %%% Equivalent content for environments that cannot represent the node as
    %%% intended.
    alt :: binary(),
    %% Reference.
    %%% Explicitness of a reference.
    reference_kind :: markdown_mdast_reference:kind(),
    %% Association.
    %%% Value that can match another node.
    %%% `identifier` is a source value: character escapes and character references
    %%% are *not* parsed.
    %%% Its value must be normalized.
    identifier :: binary(),
    %%% `label` is a string value: it works just like `title` on a link or a
    %%% `lang` on code: character escapes and character references are parsed.
    %%%
    %%% To normalize a value, collapse markdown whitespace (`[\t\n\r ]+`) to a
    %%% space, trim the optional initial and/or final space, and perform
    %%% case-folding.
    label :: markdown_option:t(binary())
}).

%% Code (phrasing).
%%
%% ```markdown
%% > | `a`
%%     ^^^
%% ```
-record(markdown_mdast_inline_code, {
    %% Text.
    %%% Content model.
    value :: binary(),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

%% Math (phrasing).
%%
%% ```markdown
%% > | $a$
%%     ^^^
%% ```
-record(markdown_mdast_inline_math, {
    %% Text.
    %%% Content model.
    value :: binary(),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

%% Parser state for an MDX JSX tag.
%%
%% JSX tags are parsed on their own.
%% They are matched together here before flow or text JSX mdast nodes are built.
-record(markdown_mdast_jsx_tag, {
    %% Optional tag name.
    %%
    %% `none` means that it is a fragment.
    name :: markdown_option:t(binary()),
    %% List of attributes.
    attributes :: markdown_vec:t(markdown_mdast_attribute_content:t()),
    %% Whether this is a closing tag.
    %%
    %% ```markdown
    %% > | </a>
    %%      ^
    %% ```
    close :: boolean(),
    %% Whether this is a self-closing tag.
    %%
    %% ```markdown
    %% > | <a/>
    %%       ^
    %% ```
    self_closing :: boolean(),
    %% Starting point.
    start :: markdown_unist_point:t(),
    %% Ending point.
    'end' :: markdown_unist_point:t()
}).

%% Link.
%%
%% ```markdown
%% > | [a](b)
%%     ^^^^^^
%% ```
-record(markdown_mdast_link, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Resource.
    %%% URL to the referenced resource.
    url :: binary(),
    %%% Advisory info for the resource, such as something that would be
    %%% appropriate for a tooltip.
    title :: markdown_option:t(binary())
}).

%% Link reference.
%%
%% ```markdown
%% > | [a]
%%     ^^^
%% ```
-record(markdown_mdast_link_reference, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Reference.
    %%% Explicitness of a reference.
    reference_kind :: markdown_mdast_reference:kind(),
    %% Association.
    %%% Value that can match another node.
    %%% `identifier` is a source value: character escapes and character references
    %%% are *not* parsed.
    %%% Its value must be normalized.
    identifier :: binary(),
    %%% `label` is a string value: it works just like `title` on a link or a
    %%% `lang` on code: character escapes and character references are parsed.
    %%%
    %%% To normalize a value, collapse markdown whitespace (`[\t\n\r ]+`) to a
    %%% space, trim the optional initial and/or final space, and perform
    %%% case-folding.
    label :: markdown_option:t(binary())
}).

%% List.
%%
%% ```markdown
%% > | * a
%%     ^^^
%% ```
-record(markdown_mdast_list, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Extra.
    %%% Ordered (`true`) or unordered (`false`).
    ordered :: boolean(),
    %%% Starting number of the list.
    %%% `none` when unordered.
    start :: markdown_option:t(markdown_types:u32()),
    %%% One or more of its children are separated with a blank line from its
    %%% siblings (when `true`), or not (when `false`).
    spread :: boolean()
}).

%% List item.
%%
%% ```markdown
%% > | * a
%%     ^^^
%% ```
-record(markdown_mdast_list_item, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Extra.
    %%% The item contains two or more children separated by a blank line
    %%% (when `true`), or not (when `false`).
    spread :: boolean(),
    %%% GFM: whether the item is done (when `true`), not done (when `false`),
    %%% or indeterminate or not applicable (`none`).
    checked :: markdown_option:t(boolean())
}).

%% Math (flow).
%%
%% ```markdown
%% > | $$
%%     ^^
%% > | a
%%     ^
%% > | $$
%%     ^^
%% ```
-record(markdown_mdast_math, {
    %% Text.
    %%% Content model.
    value :: binary(),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Extra.
    %%% Custom info relating to the node.
    meta :: markdown_option:t(binary())
}).

%% MDX: expression (flow).
%%
%% ```markdown
%% > | {a}
%%     ^^^
%% ```
-record(markdown_mdast_mdx_flow_expression, {
    %% Text.
    %%% Content model.
    value :: binary(),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Custom data on where each slice of `value` came from.
    stops :: markdown_vec:t(markdown_mdast_stop:t())
}).

%% MDX: JSX attribute.
%%
%% ```markdown
%% > | <a b />
%%        ^
%% ```
-record(markdown_mdast_mdx_jsx_attribute, {
    %% Void.
    %%% Positional info.
    %%% Position is carried by the surrounding MDX JSX node.
    %%% Key.
    name :: binary(),
    %%% Value.
    value :: markdown_option:t(markdown_mdast_attribute_value:t())
}).

%% MDX: JSX expression attribute.
%%
%% ```markdown
%% > | <a {...b} />
%%        ^
%% ```
-record(markdown_mdast_mdx_jsx_expression_attribute, {
    %% Value.
    value :: binary(),
    %% Stops
    stops :: markdown_vec:t(markdown_mdast_stop:t())
}).

%% MDX: JSX element (container).
%%
%% ```markdown
%% > | <a />
%%     ^^^^^
%% ```
-record(markdown_mdast_mdx_jsx_flow_element, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% JSX element.
    %%% Name.
    %%%
    %%% Fragments have no name.
    name :: markdown_option:t(binary()),
    %%% Attributes.
    attributes :: markdown_vec:t(markdown_mdast_attribute_content:t())
}).

%% MDX: JSX element (text).
%%
%% ```markdown
%% > | <a />.
%%     ^^^^^
%% ```
-record(markdown_mdast_mdx_jsx_text_element, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% JSX element.
    %%% Name.
    %%%
    %%% Fragments have no name.
    name :: markdown_option:t(binary()),
    %%% Attributes.
    attributes :: markdown_vec:t(markdown_mdast_attribute_content:t())
}).

%% MDX: expression (text).
%%
%% ```markdown
%% > | a {b}
%%       ^^^
%% ```
-record(markdown_mdast_mdx_text_expression, {
    %% Literal.
    %%% Content model.
    value :: binary(),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Custom data on where each slice of `value` came from.
    stops :: markdown_vec:t(markdown_mdast_stop:t())
}).

%% MDX: ESM.
%%
%% ```markdown
%% > | import a from 'b'
%%     ^^^^^^^^^^^^^^^^^
%% ```
-record(markdown_mdast_mdxjs_esm, {
    %% Literal.
    %%% Content model.
    value :: binary(),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Custom data on where each slice of `value` came from.
    stops :: markdown_vec:t(markdown_mdast_stop:t())
}).

%% Nodes.
%%
%% `inner` stores one concrete mdast node record wrapped by a constructor such
%% as `markdown_mdast_node:paragraph/1`. `annotations` is Erlang extension
%% metadata keyed by module, used by mdast extensions to attach data without
%% changing the canonical node record shapes.
-record(markdown_mdast_node, {
    inner :: markdown_mdast_node:inner(),
    annotations = #{} :: markdown_mdast_node:annotations()
}).

%% Paragraph.
%%
%% ```markdown
%% > | a
%%     ^
%% ```
-record(markdown_mdast_paragraph, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

-record(markdown_mdast_root, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

%% A reference to something.
-record(markdown_mdast_reference, {
    kind = {some, shortcut} :: markdown_option:t(markdown_mdast_reference:kind()),
    identifier = <<>> :: binary(),
    label = <<>> :: binary()
}).

%% MDX: relative byte index into a binary, to an absolute byte index into the
%% whole document.
-record(markdown_mdast_stop, {
    relative :: non_neg_integer(),
    absolute :: non_neg_integer()
}).

%% Strong.
%%
%% ```markdown
%% > | **a**
%%     ^^^^^
%% ```
-record(markdown_mdast_strong, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

%% GFM: table.
%%
%% ```markdown
%% > | | a |
%%     ^^^^^
%% > | | - |
%%     ^^^^^
%% ```
-record(markdown_mdast_table, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t()),
    %% Extra.
    %%% Represents how cells in columns are aligned.
    align :: markdown_vec:t(markdown_mdast_align:kind())
}).

%% GFM: table cell.
%%
%% ```markdown
%% > | | a |
%%     ^^^^^
%% ```
-record(markdown_mdast_table_cell, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

%% GFM: table row.
%%
%% ```markdown
%% > | | a |
%%     ^^^^^
%% ```
-record(markdown_mdast_table_row, {
    %% Parent.
    %%% Content model.
    children :: markdown_vec:t(markdown_mdast_node:t()),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

%% Text.
%%
%% ```markdown
%% > | a
%%     ^
%% ```
-record(markdown_mdast_text, {
    %% Parent.
    %%% Content model.
    value :: binary(),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

%% Thematic break.
%%
%% ```markdown
%% > | ***
%%     ^^^
%% ```
-record(markdown_mdast_thematic_break, {
    %% Void.
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

%% Frontmatter: toml.
%%
%% ```markdown
%% > | +++
%%     ^^^
%% > | a: b
%%     ^^^^
%% > | +++
%%     ^^^
%% ```
-record(markdown_mdast_toml, {
    %% Void.
    %%% Content model.
    value :: binary(),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

%% Frontmatter: yaml.
%%
%% ```markdown
%% > | ---
%%     ^^^
%% > | a: b
%%     ^^^^
%% > | ---
%%     ^^^
%% ```
-record(markdown_mdast_yaml, {
    %% Void.
    %%% Content model.
    value :: binary(),
    %%% Positional info.
    position :: markdown_option:t(markdown_unist_position:t())
}).

-endif.
