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
-module(markdown_construct_hard_break_escape).
-moduledoc """
Hard break (escape) occurs in the `text` content type.

## Grammar

Hard break (escape) forms with the following BNF
(<small>see construct documentation for character groups</small>):

```bnf
; Restriction: followed by a line ending  (that is part of the content
; instead of ending it).
hard_break_escape ::= '\\'
```

It is also possible to create a hard break with trailing whitespace.

Punctuation characters can be escaped with a similar
construct: a character escape is a backslash followed by an ASCII
punctuation character.
Arbitrary characters can be escaped with character references.

## HTML

Hard breaks in markdown relate to the HTML element `<br>`.
See [*§ 4.5.27 The `br` element* in the HTML spec][html] for more info.

## Recommendation

Always use hard break (escape), never hard break (trailing).

## Tokens

*   `HardBreakEscape`

## References

*   [`hard-break-escape.js` in `micromark`](https://github.com/micromark/micromark/blob/main/packages/micromark-core-commonmark/dev/lib/hard-break-escape.js)
*   [*§ 6.7 Hard line breaks* in `CommonMark`](https://spec.commonmark.org/0.31/#hard-line-breaks)

[html]: https://html.spec.whatwg.org/multipage/text-level-semantics.html#the-br-element
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2025-03-04", modified => "2025-03-04"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-include_lib("markdown/include/markdown_parser.hrl").

%% API
-export([
    start/1,
    'after'/1
]).

%%%=============================================================================
%%% API functions
%%%=============================================================================

-doc """
Start of hard break (escape).

```markdown
> | a\\
     ^
  | b
```
""".
-spec start(Tokenizer) -> {Tokenizer, State} when Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
start(
    Tokenizer1 = #markdown_tokenizer{
        current = {some, $\\},
        parse_state = #markdown_parse_state{
            options = #markdown_parse_options{constructs = #markdown_construct_options{hard_break_escape = true}}
        }
    }
) ->
    Tokenizer2 = markdown_tokenizer:enter(Tokenizer1, hard_break_escape),
    Tokenizer3 = markdown_tokenizer:consume(Tokenizer2),
    State = markdown_state:next(hard_break_escape_after),
    {Tokenizer3, State};
start(Tokenizer = #markdown_tokenizer{}) ->
    State = markdown_state:nok(),
    {Tokenizer, State}.

-doc """
After `\\`, at eol.

```markdown
> | a\\
      ^
  | b
```
""".
-spec 'after'(Tokenizer) -> {Tokenizer, State} when Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
'after'(Tokenizer1 = #markdown_tokenizer{current = {some, $\n}}) ->
    Tokenizer2 = markdown_tokenizer:exit(Tokenizer1, hard_break_escape),
    State = markdown_state:ok(),
    {Tokenizer2, State};
'after'(Tokenizer = #markdown_tokenizer{}) ->
    State = markdown_state:nok(),
    {Tokenizer, State}.
