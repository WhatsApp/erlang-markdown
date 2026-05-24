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
-module(markdown_construct_blank_line).
-moduledoc """
Blank lines occur in the `flow` content type.

## Grammar

Blank lines form with the following BNF
(<small>see construct documentation for character groups</small>):

```bnf
blank_line ::= *space_or_tab
```

As this construct occurs in flow, like all flow constructs, it must be
followed by an eol (line ending) or eof (end of file).

Blank lines are sometimes needed, such as to differentiate a paragraph from
a definition.
In several cases, blank lines are not needed between flow constructs,
such as between two ATX headings.
Sometimes, whether blank lines are present, changes the behavior of how
HTML is rendered, such as whether blank lines are present inside or between
list items.
More than one blank line is never needed in `CommonMark`.

Because blank lines can be empty (line endings are not considered part of
it), and events cannot be empty, blank lines are not present as an event.

## HTML

Blank lines do not relate to an element in HTML, except for the role they
play when inside or between list items.

## Recommendation

It is recommended to always use a blank line between every flow construct,
to use blank lines (consistently) between list items as desired, and to
never use more than one blank line.

## Tokens

*   `SpaceOrTab`

## References

*   [`blank-line.js` in `micromark`](https://github.com/micromark/micromark/blob/main/packages/micromark-core-commonmark/dev/lib/blank-line.js)
*   [*§ 4.9 Blank lines* in `CommonMark`](https://spec.commonmark.org/0.31/#blank-lines)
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
Start of blank line.

> 👉 **Note**: `␠` represents a space character.

```markdown
> | ␠␠␊
    ^
> | ␊
    ^
```
""".
-spec start(Tokenizer) -> {Tokenizer, State} when Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
start(Tokenizer1 = #markdown_tokenizer{current = {some, Current}}) when Current =:= $\t orelse Current =:= $\s ->
    Tokenizer2 = markdown_tokenizer:attempt(
        Tokenizer1,
        markdown_state:next(blank_line_after),
        markdown_state:nok()
    ),
    {Tokenizer3, SpaceOrTabState} = markdown_construct_partial_space_or_tab:space_or_tab(Tokenizer2),
    State = markdown_state:retry(SpaceOrTabState),
    {Tokenizer3, State};
start(Tokenizer) ->
    State = markdown_state:retry(blank_line_after),
    {Tokenizer, State}.

-doc """
At eof/eol, after optional whitespace.

```markdown
> | ␠␠␊
      ^
> | ␊
    ^
```
""".
-spec 'after'(Tokenizer) -> {Tokenizer, State} when Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
'after'(Tokenizer = #markdown_tokenizer{current = none}) ->
    State = markdown_state:ok(),
    {Tokenizer, State};
'after'(Tokenizer = #markdown_tokenizer{current = {some, $\n}}) ->
    State = markdown_state:ok(),
    {Tokenizer, State};
'after'(Tokenizer = #markdown_tokenizer{}) ->
    State = markdown_state:nok(),
    {Tokenizer, State}.
