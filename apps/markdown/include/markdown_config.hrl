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
%%% @doc Legacy configuration records for markdown parsing.
%%%
%%% This header is retained for older include users. New code should use
%%% `markdown_options:t()`, `markdown_parse_options:t()`, and
%%% `markdown_construct_options:t()` with the constructors in
%%% `markdown_options`, `markdown_parse_options`, and
%%% `markdown_construct_options`.
%%%
%%% Active runtime defaults come from those constructors, not from the record
%%% field initializers in this legacy header. The legacy records do not have
%%% companion constructor modules.
%%% @end
%%% Created :  04 Mar 2025 by Andrew Bennett <potatosaladx@meta.com>
%%%-----------------------------------------------------------------------------
%%% % @format
%%% % @oncall whatsapp_clr
-ifndef(MARKDOWN_CONFIG_HRL).
-define(MARKDOWN_CONFIG_HRL, 1).

%% Constructs record.
-record(markdown_config_constructs, {
    %% Attention.
    %%
    %% ```markdown
    %% > | a *b* c **d**.
    %%       ^^^   ^^^^^
    %% ```
    attention = false :: boolean(),

    %% Autolink.
    %%
    %% ```markdown
    %% > | a <https://example.com> b <user@example.org>.
    %%       ^^^^^^^^^^^^^^^^^^^^^   ^^^^^^^^^^^^^^^^^^
    %% ```
    autolink = false :: boolean(),

    %% Block quote.
    %%
    %% ```markdown
    %% > | > a
    %%     ^^^
    %% ```
    block_quote = false :: boolean(),

    %% Character escape.
    %%
    %% ```markdown
    %% > | a \* b
    %%       ^^
    %% ```
    character_escape = false :: boolean(),

    %% Character reference.
    %%
    %% ```markdown
    %% > | a &amp; b
    %%       ^^^^^
    %% ```
    character_reference = false :: boolean(),

    %% Code (indented).
    %%
    %% ```markdown
    %% > |     a
    %%     ^^^^^
    %% ```
    code_indented = false :: boolean(),

    %% Code (fenced).
    %%
    %% ```markdown
    %% > | ~~~js
    %%     ^^^^^
    %% > | console.log(1)
    %%     ^^^^^^^^^^^^^^
    %% > | ~~~
    %%     ^^^
    %% ```
    code_fenced = false :: boolean(),

    %% Code (text).
    %%
    %% ```markdown
    %% > | a `b` c
    %%       ^^^
    %% ```
    code_text = false :: boolean(),

    %% Definition.
    %%
    %% ```markdown
    %% > | [a]: b "c"
    %%     ^^^^^^^^^^
    %% ```
    definition = false :: boolean(),

    %% Frontmatter.
    %%
    %% ````markdown
    %% > | ---
    %%     ^^^
    %% > | title: Neptune
    %%     ^^^^^^^^^^^^^^
    %% > | ---
    %%     ^^^
    %% ````
    frontmatter = false :: boolean(),

    %% GFM: autolink literal.
    %%
    %% ```markdown
    %% > | https://example.com
    %%     ^^^^^^^^^^^^^^^^^^^
    %% ```
    gfm_autolink_literal = false :: boolean(),

    %% GFM: footnote definition.
    %%
    %% ```markdown
    %% > | [^a]: b
    %%     ^^^^^^^
    %% ```
    gfm_footnote_definition = false :: boolean(),

    %% GFM: footnote label start.
    %%
    %% ```markdown
    %% > | a[^b]
    %%      ^^
    %% ```
    gfm_label_start_footnote = false :: boolean(),

    %%
    %% ```markdown
    %% > | a ~b~ c.
    %%       ^^^
    %% ```
    gfm_strikethrough = false :: boolean(),

    %% GFM: table.
    %%
    %% ```markdown
    %% > | | a |
    %%     ^^^^^
    %% > | | - |
    %%     ^^^^^
    %% > | | b |
    %%     ^^^^^
    %% ```
    gfm_table = false :: boolean(),

    %% GFM: task list item.
    %%
    %% ```markdown
    %% > | * [x] y.
    %%       ^^^
    %% ```
    gfm_task_list_item = false :: boolean(),

    %% Hard break (escape).
    %%
    %% ```markdown
    %% > | a\
    %%      ^
    %%   | b
    %% ```
    hard_break_escape = false :: boolean(),

    %% Hard break (trailing).
    %%
    %% ```markdown
    %% > | a␠␠
    %%      ^^
    %%   | b
    %% ```
    hard_break_trailing = false :: boolean(),

    %% Heading (atx).
    %%
    %% ```markdown
    %% > | # a
    %%     ^^^
    %% ```
    heading_atx = false :: boolean(),

    %% Heading (setext).
    %%
    %% ```markdown
    %% > | a
    %%     ^^
    %% > | ==
    %%     ^^
    %% ```
    heading_setext = false :: boolean(),

    %% HTML (flow).
    %%
    %% ```markdown
    %% > | <div>
    %%     ^^^^^
    %% ```
    html_flow = false :: boolean(),

    %% HTML (text).
    %%
    %% ```markdown
    %% > | a <b> c
    %%       ^^^
    %% ```
    html_text = false :: boolean(),

    %% Label start (image).
    %%
    %% ```markdown
    %% > | a ![b](c) d
    %%       ^^
    %% ```
    label_start_image = false :: boolean(),

    %% Label start (link).
    %%
    %% ```markdown
    %% > | a [b](c) d
    %%       ^
    %% ```
    label_start_link = false :: boolean(),

    %% Label end.
    %%
    %% ```markdown
    %% > | a [b](c) d
    %%         ^^^^
    %% ```
    label_end = false :: boolean(),

    %% List items.
    %%
    %% ```markdown
    %% > | * a
    %%     ^^^
    %% ```
    list_item = false :: boolean(),

    %% Math (flow).
    %%
    %% ```markdown
    %% > | $$
    %%     ^^
    %% > | \frac{1}{2}
    %%     ^^^^^^^^^^^
    %% > | $$
    %%     ^^
    %% ```
    math_flow = false :: boolean(),

    %% Math (text).
    %%
    %% ```markdown
    %% > | a $b$ c
    %%       ^^^
    %% ```
    math_text = false :: boolean(),

    %% MDX: ESM.
    %%
    %% ```markdown
    %% > | import a from 'b'
    %%     ^^^^^^^^^^^^^^^^^
    %% ```
    %%
    %% > Note: to support ESM, pass `mdx_esm_parse` in
    %% > `markdown_parse_options:t()` too. Otherwise, ESM is treated as normal
    %% > markdown.
    mdx_esm = false :: boolean(),

    %% MDX: expression (flow).
    %%
    %% ```markdown
    %% > | {Math.PI}
    %%     ^^^^^^^^^
    %% ```
    %%
    %% > Note: you can pass `mdx_expression_parse` in
    %% > `markdown_parse_options:t()` too, to parse expressions according to a
    %% > certain grammar (typically, a programming language).
    %% > Otherwise, expressions are parsed with a basic algorithm that only
    %% > cares about braces.
    mdx_expression_flow = false :: boolean(),

    %% MDX: expression (text).
    %%
    %% ```markdown
    %% > | a {Math.PI} c
    %%       ^^^^^^^^^
    %% ```
    %%
    %% > Note: you can pass `mdx_expression_parse` in
    %% > `markdown_parse_options:t()` too, to parse expressions according to a
    %% > certain grammar (typically, a programming language).
    %% > Otherwise, expressions are parsed with a basic algorithm that only
    %% > cares about braces.
    mdx_expression_text = false :: boolean(),

    %% MDX: JSX (flow).
    %%
    %% ```markdown
    %% > | <Component />
    %%     ^^^^^^^^^^^^^
    %% ```
    %%
    %% > Note: pass `html_flow => false` to use this, as `html_flow` is
    %% > preferred over `mdx_jsx_flow` when both are enabled.
    %%
    %% > Note: you can pass `mdx_expression_parse` in
    %% > `markdown_parse_options:t()` too, to parse expressions in JSX
    %% > according to a certain grammar (typically, a programming language).
    %% > Otherwise, expressions are parsed with a basic algorithm that only
    %% > cares about braces.
    mdx_jsx_flow = false :: boolean(),

    %% MDX: JSX (text).
    %%
    %% ```markdown
    %% > | a <Component /> c
    %%       ^^^^^^^^^^^^^
    %% ```
    %%
    %% > Note: pass `html_text => false` to use this, as `html_text` is
    %% > preferred over `mdx_jsx_text` when both are enabled.
    %%
    %% > Note: you can pass `mdx_expression_parse` in
    %% > `markdown_parse_options:t()` too, to parse expressions in JSX
    %% > according to a certain grammar (typically, a programming language).
    %% > Otherwise, expressions are parsed with a basic algorithm that only
    %% > cares about braces.
    mdx_jsx_text = false :: boolean(),

    %% Thematic break.
    %%
    %% ```markdown
    %% > | ***
    %%     ^^^
    %% ```
    thematic_break = false :: boolean()
}).

%% Record for parsing options.
%%
%% @type parse_options() :: #markdown_config_parse_opts{
%%    constructs              :: #markdown_config_constructs{},
%%    gfm_strikethrough_single_tilde :: boolean(),
%%    math_text_single_dollar :: boolean(),
%%    mdx_expression_parse    :: markdown_mdx:expression_parse() | undefined,
%%    mdx_esm_parse           :: markdown_mdx:esm_parse() | undefined
%% }.

-record(markdown_config_parse_opts, {
    %% Which constructs to enable and disable.
    %% @type constructs() :: #markdown_config_constructs{}
    %%
    %% The default is to follow `CommonMark`.
    %%
    %% == Examples ==
    %%
    %% ```erlang
    %% % `erlang-markdown` follows CommonMark by default:
    %% {ok, <<"<pre><code>indented code?\n</code></pre>">>} =
    %%     markdown:to_html(<<"    indented code?">>),
    %%
    %% % Pass `constructs` to choose what to enable and disable:
    %% Options = markdown_options:default(#{
    %%     parse => #{
    %%         constructs => #{
    %%             code_indented => false
    %%         }
    %%     }
    %% }),
    %% {ok, <<"<p>indented code?</p>">>} =
    %%     markdown:to_html_with_options(
    %%         <<"    indented code?">>,
    %%         Options
    %%     )
    %% ```
    constructs = #markdown_config_constructs{} :: #markdown_config_constructs{},

    %% Whether to support GFM strikethrough with a single tilde
    %%
    %% This option does nothing if `gfm_strikethrough` is not turned on in
    %% `constructs`.
    %% This option does not affect strikethrough with double tildes.
    %%
    %% The active `markdown_parse_options` default is `true`, which follows how
    %% markdown on `github.com` works, as strikethrough with single tildes is
    %% supported. The legacy record initializer below remains `false`.
    %% Pass `false`, to follow the GFM spec more strictly, by not allowing
    %% strikethrough with single tildes.
    %%
    %% == Examples ==
    %%
    %% ```erlang
    %% % `erlang-markdown` supports single tildes by default:
    %% {ok, <<"<p><del>a</del></p>">>} =
    %%     markdown:to_html_with_options(
    %%         <<"~a~">>,
    %%         markdown_options:gfm()
    %%     ),
    %%
    %% % Pass `gfm_strikethrough_single_tilde => false` to turn that off:
    %% StrictGfm = markdown_options:gfm(#{
    %%     parse => #{
    %%         gfm_strikethrough_single_tilde => false
    %%     }
    %% }),
    %% {ok, <<"<p>~a~</p>">>} =
    %%     markdown:to_html_with_options(
    %%         <<"~a~">>,
    %%         StrictGfm
    %%     )
    %% ```
    gfm_strikethrough_single_tilde = false :: boolean(),

    %% Whether to support math (text) with a single dollar
    %%
    %% This option does nothing if `math_text` is not turned on in
    %% `constructs`.
    %% This option does not affect math (text) with two or more dollars.
    %%
    %% The active `markdown_parse_options` default is `true`, which is closer
    %% to how code (text) and Pandoc work, as it allows math with a single
    %% dollar to form. The legacy record initializer below remains `false`.
    %% However, single dollars can interfere with "normal" dollars in text.
    %% Pass `false`, to only allow math (text) to form when two or more
    %% dollars are used.
    %% If you pass `false`, you can still use two or more dollars for text
    %% math.
    %%
    %% == Examples ==
    %%
    %% ```erlang
    %% % `erlang-markdown` supports single dollars by default:
    %% MathOptions = markdown_options:default(#{
    %%     parse => #{
    %%         constructs => #{
    %%             math_text => true
    %%         }
    %%     }
    %% }),
    %% {ok, <<"<p><code class=\"language-math math-inline\">a</code></p>">>} =
    %%     markdown:to_html_with_options(
    %%         <<"$a$">>,
    %%         MathOptions
    %%     ),
    %%
    %% % Pass `math_text_single_dollar => false` to turn that off:
    %% StrictMathOptions = markdown_options:default(#{
    %%     parse => #{
    %%         constructs => #{
    %%             math_text => true
    %%         },
    %%         math_text_single_dollar => false
    %%     }
    %% }),
    %% {ok, <<"<p>$a$</p>">>} =
    %%     markdown:to_html_with_options(
    %%         <<"$a$">>,
    %%         StrictMathOptions
    %%     )
    %% ```
    math_text_single_dollar = false :: boolean(),

    %% Function to parse expressions with.
    %%
    %% This function can be used to add support for arbitrary programming
    %% languages within expressions.
    %%
    %% It only makes sense to pass this when compiling to a syntax tree
    %% with `markdown:to_mdast/2`.
    %%
    %% The test suite includes SWC-backed callback examples in
    %% `markdown_test_utils_swc`.
    % mdx_expression_parse :: fun((binary()) -> term()) | undefined,
    mdx_expression_parse = none :: markdown_types:option(markdown_mdx:expression_parse()),

    %% Function to parse ESM with.
    %%
    %% This function can be used to add support for arbitrary programming
    %% languages within ESM blocks, however, the keywords (`export`,
    %% `import`) are currently hardcoded JavaScript-specific.
    %%
    %% @note Please raise an issue if you're interested in expanding MDX ESM
    %% parsing beyond JavaScript-specific module syntax.
    %%
    %% It only makes sense to pass this when compiling to a syntax tree
    %% with `markdown:to_mdast/2`.
    %%
    %% The test suite includes SWC-backed callback examples in
    %% `markdown_test_utils_swc`.
    mdx_esm_parse = none :: markdown_types:option(markdown_mdx:esm_parse())
}).

-endif.
