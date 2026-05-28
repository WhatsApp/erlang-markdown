defmodule ExDoc.DocASTTest do
  use ExUnit.Case, async: true

  alias ExDoc.DocAST

  @erlang ExDoc.Language.Erlang

  test "highlights erlang code blocks with Makeup token spans" do
    ast = {:pre, [], [{:code, [class: "erlang"], ["ok."], %{}}], %{}}

    html =
      ast
      |> DocAST.highlight(@erlang)
      |> DocAST.to_html()

    assert html =~ ~s(class="makeup erlang")
    assert html =~ ~s(translate="no")
    assert html =~ ~s(<span class="ss">ok</span>)
  end

  test "leaves unknown code block languages untouched" do
    ast = {:pre, [], [{:code, [class: "not-a-language"], ["ok."], %{}}], %{}}

    assert DocAST.highlight(ast, @erlang) == ast
  end

  test "highlights shell prompts for unclassified dollar-prefixed blocks" do
    ast = {:pre, [], [{:code, [], ["$ rebar3 ct"], %{}}], %{}}

    html =
      ast
      |> DocAST.highlight(@erlang)
      |> DocAST.to_html()

    assert html =~ ~s(class="makeup shell")
    assert html =~ ~s(<span class="gp unselectable">$ </span>)
    assert html =~ "rebar3 ct"
  end
end
