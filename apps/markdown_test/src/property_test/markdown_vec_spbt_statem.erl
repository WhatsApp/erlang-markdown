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
-module(markdown_vec_spbt_statem).
-moduledoc """
PropEr state-machine model for `markdown_vec`.

The property drives generated `markdown_vec` commands through
`markdown_vec_spbt_shim` and compares each result with `markdown_list_vec`, the
list-backed model. The state is `none` before vector creation and
`{some, #{model := List, system := Vec}}` after a vector exists, so each
mutating command can update both representations in lockstep.

`command/1` defines the active coverage boundary. `categorize/2` classifies
the operation shapes used by result comparison, including some operations that
are not currently emitted as generated commands. Those non-emitted operations
remain outside this state machine until they have command generators with
appropriate preconditions and state updates.
""".
-moduledoc #{author => ["Andrew Bennett <potatosaladx@meta.com>"]}.
-moduledoc #{created => "2026-05-26", modified => "2026-05-26"}.
-moduledoc #{copyright => "Meta Platforms, Inc. and affiliates."}.
-compile(warn_missing_spec_all).
-oncall("whatsapp_clr").

-behaviour(proper_statem).

-include_lib("common_test/include/ct.hrl").
-include_lib("markdown_test/include/proper_markdown_test.hrl").

%% proper_statem callbacks
-export([
    initial_state/0,
    command/1,
    precondition/2,
    postcondition/3,
    next_state/3
]).
%% Helper API
-export([
    item/0,
    map_fun/0,
    reduce_func/0,
    reduce_right_func/0,
    reduce_right_while_func/0,
    reduce_while_func/0,
    sort_by_func/0,
    sort_by_key_func/0,
    unwrap/2
]).

%% Types
-type category() :: iterator | mutate | mutate_query | mutate_split | query | transform.
-type data() :: data(item()).
-type data(Item) :: #{model := markdown_list_vec:t(Item), system := markdown_vec:t(Item)}.
-type dynamic_state() :: dynamic_state(item()).
-type dynamic_state(Item) :: markdown_option:t(data(Item)).
-type item() :: dynamic().
-type symbolic_state() :: symbolic_state(item()).
-type symbolic_state(Item) :: markdown_option:t(data(Item)).

-export_type([
    symbolic_state/0,
    dynamic_state/0
]).

%% Macros.
-define(MODEL, markdown_list_vec).
-define(SHIM, markdown_vec_spbt_shim).
-define(SYSTEM, markdown_vec).
-define(call_error(Func, Args), {call, ?SHIM, Func, [#{module => ?SYSTEM, expect => error} | Args]}).
-define(call_false(Func, Args), {call, ?SHIM, Func, [#{module => ?SYSTEM, expect => false} | Args]}).
-define(call_none(Func, Args), {call, ?SHIM, Func, [#{module => ?SYSTEM, expect => none} | Args]}).
-define(call_ok(Func, Args), {call, ?SHIM, Func, [#{module => ?SYSTEM, expect => ok} | Args]}).
-define(call_some(Func, Args), {call, ?SHIM, Func, [#{module => ?SYSTEM, expect => some} | Args]}).
-define(call_true(Func, Args), {call, ?SHIM, Func, [#{module => ?SYSTEM, expect => true} | Args]}).
% -define(is_symbol(X),
%     (is_tuple(X) andalso
%         ((tuple_size(X) =:= 2 andalso element(1, (X)) =:= var) orelse
%             (tuple_size(X) =:= 4 andalso element(1, (X)) =:= call)))
% ).

%%%=============================================================================
%%% proper_statem callbacks
%%%=============================================================================

-doc "Return the symbolic initial state before a vector has been created.".
-spec initial_state() -> symbolic_state().
initial_state() ->
    none.

-doc "Generate a command that is valid for the current symbolic vector state.".
-spec command(symbolic_state()) -> proper_types:type().
command(none) ->
    oneof([
        % new/0
        ?call_ok(new, [])
        % from/1
        % from_iterator/1
        % from_list/1
    ]);
command({some, #{model := List, system := Vec}}) ->
    AlwaysCommands =
        [
            % append/2
            % {call, ?SHIM, append, [?SYSTEM, Vec, oneof([Vec])]},
            % flatten/1
            % ?call_ok(flatten, [Vec]),
            % is_empty/1
            ?call_ok(is_empty, [Vec]),
            % iterator/1
            % iterator/2
            % map/2
            ?call_ok(map, [Vec, map_fun()]),
            % next/1
            % push/2
            ?call_ok(push, [Vec, item()]),
            % reduce/3
            ?call_ok(reduce, [Vec, integer(), reduce_func()]),
            % reduce_right/3
            ?call_ok(reduce_right, [Vec, integer(), reduce_right_func()]),
            % reduce_right_while/3
            ?call_ok(reduce_right_while, [Vec, integer(), reduce_right_while_func()]),
            % reduce_while/3
            ?call_ok(reduce_while, [Vec, integer(), reduce_while_func()]),
            % size/1
            ?call_ok(size, [Vec]),
            % sort/1
            ?call_ok(sort, [Vec]),
            % sort_by/2
            ?call_ok(sort_by, [Vec, sort_by_func()]),
            % sort_by_key/2
            ?call_ok(sort_by_key, [Vec, sort_by_key_func()]),
            % to_list/1
            ?call_ok(to_list, [Vec])
            % update/3
            % update_last/2
        ],
    MaybeChoices =
        case List of
            [] ->
                IndexNegative = neg_integer(),
                IndexNonNegative = non_neg_integer(),
                IndexNonZero = oneof([IndexNegative, integer(1, inf)]),
                [
                    % contains/2
                    ?call_false(contains, [Vec, item()]),
                    % first/1
                    ?call_error(first, [Vec]),
                    % first_option/1
                    ?call_none(first_option, [Vec]),
                    % get/2
                    ?call_error(get, [Vec, integer()]),
                    % get_option/2
                    ?call_error(get_option, [Vec, IndexNegative]),
                    ?call_none(get_option, [Vec, IndexNonNegative]),
                    % insert/3
                    ?call_error(insert, [Vec, IndexNonZero, item()]),
                    ?call_ok(insert, [Vec, 0, item()]),
                    % last/1
                    ?call_error(last, [Vec]),
                    % last_option/1
                    ?call_none(last_option, [Vec]),
                    % pop/1
                    ?call_error(pop, [Vec]),
                    % pop_option/1
                    ?call_none(pop_option, [Vec]),
                    % set/3
                    ?call_error(set, [Vec, integer(), item()]),
                    % set_last/2
                    ?call_error(set_last, [Vec, item()]),
                    % split_off/2
                    ?call_error(split_off, [Vec, IndexNonZero]),
                    ?call_ok(split_off, [Vec, 0]),
                    % swap/3
                    ?call_error(swap, [Vec, integer(), integer()]),
                    % swap_remove/2
                    ?call_error(swap_remove, [Vec, integer()]),
                    % take/2
                    ?call_error(take, [Vec, integer()]),
                    % truncate/2
                    ?call_error(truncate, [Vec, IndexNonZero]),
                    ?call_ok(truncate, [Vec, 0])
                ];
            [_ | _] ->
                IndexBadLow = neg_integer(),
                IndexBadHigh = integer(length(List), inf),
                IndexBadHigher = integer(length(List) + 1, inf),
                IndexBad = oneof([IndexBadLow, IndexBadHigh]),
                IndexBadExclusive = oneof([IndexBadLow, IndexBadHigher]),
                IndexGood = integer(0, length(List) - 1),
                ItemBad = ?SUCHTHAT(Item, item(), not markdown_list_vec:contains(List, Item)),
                ItemGood = oneof(List),
                [
                    % contains/2
                    ?call_false(contains, [Vec, ItemBad]),
                    ?call_true(contains, [Vec, ItemGood]),
                    % first/1
                    ?call_ok(first, [Vec]),
                    % first_option/1
                    ?call_some(first_option, [Vec]),
                    % get/2
                    ?call_error(get, [Vec, IndexBad]),
                    ?call_ok(get, [Vec, IndexGood]),
                    % get_option/2
                    ?call_error(get_option, [Vec, IndexBadLow]),
                    ?call_none(get_option, [Vec, IndexBadHigh]),
                    ?call_some(get_option, [Vec, IndexGood]),
                    % insert/3
                    ?call_error(insert, [Vec, IndexBad, item()]),
                    ?call_ok(insert, [Vec, IndexGood, item()]),
                    % last/1
                    ?call_ok(last, [Vec]),
                    % last_option/1
                    ?call_some(last_option, [Vec]),
                    % pop/1
                    ?call_ok(pop, [Vec]),
                    % pop_option/1
                    ?call_some(pop_option, [Vec]),
                    % set/3
                    ?call_error(set, [Vec, IndexBad, item()]),
                    ?call_ok(set, [Vec, IndexGood, item()]),
                    % set_last/2
                    ?call_ok(set_last, [Vec, item()]),
                    % split_off/2
                    ?call_error(split_off, [Vec, IndexBadExclusive]),
                    ?call_ok(split_off, [Vec, IndexGood]),
                    % swap/3
                    ?call_error(swap, [Vec, IndexBad, IndexBad]),
                    ?call_error(swap, [Vec, IndexGood, IndexBad]),
                    ?call_error(swap, [Vec, IndexBad, IndexGood]),
                    ?call_ok(swap, [Vec, IndexGood, IndexGood]),
                    % swap_remove/2
                    ?call_error(swap_remove, [Vec, IndexBad]),
                    ?call_ok(swap_remove, [Vec, IndexGood]),
                    % take/2
                    ?call_error(take, [Vec, IndexBad]),
                    ?call_ok(take, [Vec, IndexGood]),
                    % truncate/2
                    ?call_error(truncate, [Vec, IndexBadExclusive]),
                    ?call_ok(truncate, [Vec, IndexGood])
                ]
        end,
    oneof(AlwaysCommands ++ MaybeChoices).

-doc "Reject generated calls that do not match the current symbolic state.".
-spec precondition(SymbolicState, SymbolicCall) -> boolean() when
    SymbolicState :: symbolic_state(),
    SymbolicCall :: proper_statem:symbolic_call().
precondition(none, _SymbolicCall = {call, _, Func, [_Metadata | Args]}) ->
    case {Func, Args} of
        {new, []} ->
            true;
        _ ->
            false
    end;
precondition({some, _Data}, SymbolicCall = {call, _, _Func, [_Metadata | _Args]}) ->
    not precondition(none, SymbolicCall).

-doc "Compare the system result with the list-backed model result.".
-spec postcondition(DynamicState, SymbolicCall, Result) -> boolean() when
    DynamicState :: dynamic_state(),
    SymbolicCall :: proper_statem:symbolic_call(),
    Result :: dynamic().
postcondition(DynamicState = none, SymbolicCall = {call, _, Func, [Metadata = #{module := ?SYSTEM} | Args]}, Result) ->
    Category = categorize(Func, Args),
    NewArgs = [Metadata#{module := ?MODEL} | Args],
    case erlang:apply(?SHIM, Func, NewArgs) of
        {ok, List} when is_list(List) andalso Category =:= mutate ->
            Vec = ?SYSTEM:from_list(List),
            postcondition(DynamicState, SymbolicCall, Result, Category, {ok, Vec});
        error ->
            postcondition(DynamicState, SymbolicCall, Result, Category, error)
    end;
postcondition(
    DynamicState = {some, #{model := List1, system := Vec1}},
    SymbolicCall = {call, _, Func, [Metadata = #{module := ?SYSTEM} | Args]},
    Result
) ->
    Category = categorize(Func, Args),
    case {Func, Args} of
        {_, [Vec1 | InstanceArgs]} ->
            NewArgs = [Metadata#{module := ?MODEL}, List1 | InstanceArgs],
            case erlang:apply(?SHIM, Func, NewArgs) of
                {ok, List2} when is_list(List2) andalso Category =:= mutate ->
                    Vec2 = ?SYSTEM:from_list(List2),
                    postcondition(DynamicState, SymbolicCall, Result, Category, {ok, Vec2});
                {ok, {List2, Response}} when is_list(List2) andalso Category =:= mutate_query ->
                    Vec2 = ?SYSTEM:from_list(List2),
                    postcondition(DynamicState, SymbolicCall, Result, Category, {ok, {Vec2, Response}});
                {ok, {List2, SplitList}} when
                    is_list(List2) andalso is_list(SplitList) andalso Category =:= mutate_split
                ->
                    Vec2 = ?SYSTEM:from_list(List2),
                    SplitVec = ?SYSTEM:from_list(SplitList),
                    postcondition(DynamicState, SymbolicCall, Result, Category, {ok, {Vec2, SplitVec}});
                {ok, Response} when Category =:= query ->
                    postcondition(DynamicState, SymbolicCall, Result, Category, {ok, Response});
                {ok, Transformed} when Category =:= transform ->
                    postcondition(DynamicState, SymbolicCall, Result, Category, {ok, Transformed});
                error ->
                    postcondition(DynamicState, SymbolicCall, Result, Category, error)
            end
    end.

-spec postcondition(DynamicState, SymbolicCall, Result, Category, ExpectedResult) -> boolean() when
    DynamicState :: dynamic_state(),
    SymbolicCall :: proper_statem:symbolic_call(),
    Result :: dynamic(),
    Category :: category(),
    ExpectedResult :: dynamic().
postcondition(
    DynamicState, SymbolicCall = {call, _, _Func, [#{expect := Expect} | _Args]}, Result, Category, ExpectedResult
) ->
    ResultIsExpected =
        case Result of
            error when Expect =:= error ->
                true;
            {ok, false} when Expect =:= false andalso Category =:= query ->
                true;
            {ok, none} when Expect =:= none andalso Category =:= query ->
                true;
            {ok, {_, none}} when Expect =:= none andalso Category =:= mutate_query ->
                true;
            {ok, _} when Expect =:= ok ->
                true;
            {ok, {some, _}} when Expect =:= some andalso Category =:= query ->
                true;
            {ok, {_, {some, _}}} when Expect =:= some andalso Category =:= mutate_query ->
                true;
            {ok, true} when Expect =:= true andalso Category =:= query ->
                true;
            _ ->
                false
        end,
    case ResultIsExpected andalso Result =:= ExpectedResult of
        true ->
            true;
        false ->
            ct:log(
                error,
                ?MAX_IMPORTANCE,
                "Error: postcondition failure in ~w:~s/~w~nState = ~tp~nSymbolicCall = ~tp~nResult = ~tp~nExpectedResult = ~tp~nCategory = ~tp~nExpect = ~tp~nResultIsExpected = ~tp~n",
                [
                    ?MODULE,
                    ?FUNCTION_NAME,
                    ?FUNCTION_ARITY,
                    DynamicState,
                    SymbolicCall,
                    Result,
                    ExpectedResult,
                    Category,
                    Expect,
                    ResultIsExpected
                ]
            ),
            false
    end.

-doc "Advance the symbolic or dynamic model after a successful generated call.".
-spec next_state(State, Result, SymbolicCall) -> State when
    State :: symbolic_state() | dynamic_state(),
    Result :: dynamic(),
    SymbolicCall :: proper_statem:symbolic_call().
next_state(none, Result, _SymbolicCall = {call, _, Func, [Metadata = #{module := ?SYSTEM} | Args]}) ->
    Category = categorize(Func, Args),
    NewArgs = [Metadata#{module := ?MODEL} | Args],
    case erlang:apply(?SHIM, Func, NewArgs) of
        {ok, List} when is_list(List) andalso Category =:= mutate ->
            Data = #{model => List, system => unwrap(Category, Result)},
            {some, Data}
    end;
next_state(
    {some, Data1 = #{model := List1, system := Vec1}},
    Result,
    _SymbolicCall = {call, _, Func, [Metadata = #{module := ?SYSTEM} | Args]}
) ->
    Category = categorize(Func, Args),
    case {Func, Args} of
        {_, [Vec1 | InstanceArgs]} ->
            NewArgs = [Metadata#{module := ?MODEL}, List1 | InstanceArgs],
            case erlang:apply(?SHIM, Func, NewArgs) of
                {ok, List2} when is_list(List2) andalso Category =:= mutate ->
                    Vec2 = unwrap(Category, Result),
                    Data2 = Data1#{model => List2, system => Vec2},
                    {some, Data2};
                {ok, {List2, _Response}} when is_list(List2) andalso Category =:= mutate_query ->
                    Vec2 = unwrap(Category, Result),
                    Data2 = Data1#{model => List2, system => Vec2},
                    {some, Data2};
                {ok, {List2, SplitList}} when
                    is_list(List2) andalso is_list(SplitList) andalso Category =:= mutate_split
                ->
                    Vec2 = unwrap(Category, Result),
                    Data2 = Data1#{model => List2, system => Vec2},
                    {some, Data2};
                {ok, _Response} when Category =:= query ->
                    {some, Data1};
                {ok, _Transformed} when Category =:= transform ->
                    {some, Data1};
                error ->
                    {some, Data1}
            end
    end.

%%%=============================================================================
%%% Helper Functions
%%%=============================================================================

-spec categorize(Func, Args) -> Category when
    Func :: atom(),
    Args :: [dynamic()],
    Category :: iterator | mutate | mutate_query | mutate_split | query | transform.
categorize(Func, Args) ->
    case {Func, Args} of
        {append, [_, _]} ->
            mutate;
        {contains, [_, _]} ->
            query;
        {first, [_]} ->
            query;
        {first_option, [_]} ->
            query;
        {flatten, [_]} ->
            mutate;
        {from, [_]} ->
            mutate;
        {from_iterator, [_]} ->
            mutate;
        {from_list, [_]} ->
            mutate;
        {get, [_, _]} ->
            query;
        {get_option, [_, _]} ->
            query;
        {insert, [_, _, _]} ->
            mutate;
        {is_empty, [_]} ->
            query;
        {iterator, [_]} ->
            iterator;
        {iterator, [_, _]} ->
            iterator;
        {last, [_]} ->
            query;
        {last_option, [_]} ->
            query;
        {map, [_, _]} ->
            mutate;
        {new, []} ->
            mutate;
        {next, [_]} ->
            iterator;
        {pop, [_]} ->
            mutate_query;
        {pop_option, [_]} ->
            mutate_query;
        {push, [_, _]} ->
            mutate;
        {reduce, [_, _, _]} ->
            transform;
        {reduce_right, [_, _, _]} ->
            transform;
        {reduce_right_while, [_, _, _]} ->
            transform;
        {reduce_while, [_, _, _]} ->
            transform;
        {remove, [_, _]} ->
            mutate;
        {remove_first, [_]} ->
            mutate;
        {remove_last, [_]} ->
            mutate;
        {resize, [_, _]} ->
            mutate;
        {reverse, [_]} ->
            mutate;
        {set, [_, _, _]} ->
            mutate;
        {set_last, [_, _]} ->
            mutate;
        {size, [_]} ->
            query;
        {sort, [_]} ->
            mutate;
        {sort_by, [_, _]} ->
            mutate;
        {sort_by_key, [_, _]} ->
            mutate;
        {split_off, [_, _]} ->
            mutate_split;
        {swap, [_, _, _]} ->
            mutate;
        {swap_remove, [_, _]} ->
            mutate_query;
        {take, [_, _]} ->
            mutate_query;
        {to_list, [_]} ->
            transform;
        {truncate, [_, _]} ->
            mutate;
        {update, [_, _, _]} ->
            mutate;
        {update_last, [_, _]} ->
            mutate
    end.

-spec deterministic_uniform_real(AccIn) -> {Real, AccOut} when AccIn :: dynamic(), Real :: float(), AccOut :: integer().
deterministic_uniform_real(AccIn) ->
    RandSeed =
        case AccIn of
            _ when is_integer(AccIn) ->
                AccIn;
            _ ->
                erlang:phash2(AccIn)
        end,
    RandState1 = rand:seed_s(default, RandSeed),
    {RandReal, RandState2} = rand:uniform_real_s(RandState1),
    AccOut = erlang:phash2(rand:export_seed_s(RandState2)),
    {RandReal, AccOut}.

-doc "Generate vector items, including option-shaped values and arbitrary terms.".
-spec item() -> proper_types:type().
item() ->
    oneof([
        none,
        {some, none},
        undefined,
        term()
    ]).

-doc "Generate deterministic index-aware mapping functions.".
-spec map_fun() -> proper_types:type().
map_fun() ->
    ?LET(
        Seed,
        term(),
        fun(Index, Item) ->
            erlang:phash2({Seed, Index, Item})
        end
    ).

-doc "Generate deterministic left-to-right reducer functions.".
-spec reduce_func() -> proper_types:type().
reduce_func() ->
    ?LET(
        Seed,
        term(),
        fun(Index, Item, AccIn) ->
            AccIn bxor erlang:phash2({Seed, Index, Item})
        end
    ).

-doc "Generate deterministic right-to-left reducer functions.".
-spec reduce_right_func() -> proper_types:type().
reduce_right_func() ->
    ?LET(
        Seed,
        term(),
        fun(Index, Item, AccIn) ->
            bnot (AccIn bxor erlang:phash2({Seed, Index, Item}))
        end
    ).

-doc "Generate deterministic right-to-left reducers that may halt early.".
-spec reduce_right_while_func() -> proper_types:type().
reduce_right_while_func() ->
    ?LET(
        Seed,
        term(),
        oneof([
            % Halt: always
            fun(Index, Item, AccIn) ->
                {halt, bnot (AccIn bxor erlang:phash2({Seed, Index, Item}))}
            end,
            % Halt: maybe
            ?LET(
                Threshold,
                float(0.0, 1.0),
                fun(Index, Item, AccIn) ->
                    {RandReal, AccOut1} = deterministic_uniform_real(AccIn),
                    AccOut2 = bnot (AccOut1 bxor erlang:phash2({Seed, Index, Item})),
                    case RandReal < Threshold of
                        true ->
                            {halt, AccOut2};
                        false ->
                            {cont, AccOut2}
                    end
                end
            ),
            % Halt: never
            fun(Index, Item, AccIn) ->
                {cont, bnot (AccIn bxor erlang:phash2({Seed, Index, Item}))}
            end
        ])
    ).

-doc "Generate deterministic left-to-right reducers that may halt early.".
-spec reduce_while_func() -> proper_types:type().
reduce_while_func() ->
    ?LET(
        Seed,
        term(),
        oneof([
            % Halt: always
            fun(Index, Item, AccIn) ->
                {halt, AccIn bxor erlang:phash2({Seed, Index, Item})}
            end,
            % Halt: maybe
            ?LET(
                Threshold,
                float(0.0, 1.0),
                fun(Index, Item, AccIn) ->
                    {RandReal, AccOut1} = deterministic_uniform_real(AccIn),
                    AccOut2 = AccOut1 bxor erlang:phash2({Seed, Index, Item}),
                    case RandReal < Threshold of
                        true ->
                            {halt, AccOut2};
                        false ->
                            {cont, AccOut2}
                    end
                end
            ),
            % Halt: never
            fun(Index, Item, AccIn) ->
                {cont, AccIn bxor erlang:phash2({Seed, Index, Item})}
            end
        ])
    ).

% reduce_while_func

-doc "Generate deterministic index-aware ordering predicates.".
-spec sort_by_func() -> proper_types:type().
sort_by_func() ->
    ?LET(
        Seed,
        term(),
        fun(AIndex, AItem, BIndex, BItem) ->
            erlang:phash2({Seed, AIndex, AItem}) =< erlang:phash2({Seed, BIndex, BItem})
        end
    ).

-doc "Generate deterministic index-aware sort key functions.".
-spec sort_by_key_func() -> proper_types:type().
sort_by_key_func() ->
    ?LET(
        Seed,
        term(),
        fun(Index, Item) ->
            erlang:phash2({Seed, Index, Item})
        end
    ).

-doc "Extract the updated vector from a mutating result or defer extraction symbolically.".
-spec unwrap(Category, Result) -> MaybeResult when
    Category :: mutate | mutate_query | mutate_split,
    Result :: dynamic(),
    MaybeResult :: dynamic().
unwrap(mutate, {ok, Vec}) ->
    Vec;
unwrap(mutate_query, {ok, {Vec, _Response}}) ->
    Vec;
unwrap(mutate_split, {ok, {Vec, _SplitVec}}) ->
    Vec;
unwrap(Category, Var = {var, _}) ->
    {call, ?MODULE, unwrap, [Category, Var]};
unwrap(Category, Call = {call, _, _, _}) ->
    {call, ?MODULE, unwrap, [Category, Call]}.
