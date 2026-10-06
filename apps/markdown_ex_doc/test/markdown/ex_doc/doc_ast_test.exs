defmodule Markdown.ExDoc.DocASTTest do
  use ExUnit.Case, async: true

  alias Markdown.ExDoc.DocAST

  @erlang Markdown.ExDoc.Language.Erlang

  test "parses charlist content types from edoc chunks" do
    assert DocAST.parse!("Call `ok/0`.", ~c"text/markdown", []) == [
             {:p, [], ["Call ", {:code, [class: "inline"], ["ok/0"], %{}}, "."], %{}}
           ]
  end

  test "parses charlist markdown payloads from edoc chunks" do
    assert DocAST.parse!(~c"Call `ok/0`.", "text/markdown", []) == [
             {:p, [], ["Call ", {:code, [class: "inline"], ["ok/0"], %{}}, "."], %{}}
           ]
  end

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

  test "highlights HTML fences with tag tokens and deterministic groups" do
    html =
      "```html\n<table>\n<tr><td>value</td></tr>\n</table>\n```"
      |> DocAST.parse!("text/markdown", [])
      |> DocAST.highlight(@erlang)
      |> DocAST.to_html()

    assert html =~ ~s(<code class="makeup html" translate="no">)
    assert html =~ ~s(<span class="nt">table</span>)
    assert html =~ ~s(data-group-id="group-1")
    assert html =~ ~s(<span class="s">value</span>)
  end

  test "includes the release executable's C lexer" do
    html =
      "```c\nint main(void) { return 0; }\n```"
      |> DocAST.parse!("text/markdown", [])
      |> DocAST.highlight(@erlang)
      |> DocAST.to_html()

    assert html =~ ~s(<code class="makeup c" translate="no">)
    assert html =~ ~s(<span class="kt">int</span>)
    assert html =~ ~s(<span class="k">return</span>)
  end

  test "registers every upstream shell alias and retains its final code newline" do
    for language <- ~w(shell console sh bash zsh) do
      html =
        "```#{language}\nREBAR_BASE_DIR=_build/fresh rebar3 as test,analysis compile\n```"
        |> DocAST.parse!("text/markdown", [])
        |> DocAST.highlight(@erlang)
        |> DocAST.to_html()

      assert html =~ ~s(<code class="makeup #{language}" translate="no">)
      assert html =~ "REBAR_BASE_DIR=_build/fresh rebar3 as test,analysis compile\n</span>"
    end
  end

  test "shell fences preserve indentation and blank final lines" do
    html =
      "```sh\n  first\n    second\n\n```"
      |> DocAST.parse!("text/markdown", [])
      |> DocAST.highlight(@erlang)
      |> DocAST.to_html()

    assert html =~ "  first\n</span>"
    assert html =~ "    second\n</span>"
    assert html =~ "\n</span></code></pre>"
  end

  test "highlighted grouping identifiers are reproducible" do
    ast = {:pre, [], [{:code, [class: "erlang"], ["hello(Name) -> [Name]."], %{}}], %{}}
    first = ast |> DocAST.highlight(@erlang) |> DocAST.to_html()
    second = ast |> DocAST.highlight(@erlang) |> DocAST.to_html()

    assert first =~ "data-group-id="
    assert first == second
  end

  test "sectionizes nested h2 and h3 ranges" do
    ast = [
      {:p, [], ["Intro"], %{}},
      {:h2, [id: "getting-started"], ["Getting started"], %{}},
      {:p, [], ["First section"], %{}},
      {:h3, [id: "hello-world"], ["Hello world"], %{}},
      {:p, [], ["Card"], %{}},
      {:h2, [id: "types"], ["Types"], %{}}
    ]

    assert DocAST.sectionize(ast, [:h2, :h3]) == [
             {:p, [], ["Intro"], %{}},
             {:section, [class: "h2"],
              [
                {:h2, [id: "getting-started"], ["Getting started"], %{}},
                {:p, [], ["First section"], %{}},
                {:section, [class: "h3"],
                 [
                   {:h3, [id: "hello-world"], ["Hello world"], %{}},
                   {:p, [], ["Card"], %{}}
                 ], %{}}
              ], %{}},
             {:section, [class: "h2"], [{:h2, [id: "types"], ["Types"], %{}}], %{}}
           ]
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
