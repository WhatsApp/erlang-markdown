defmodule MarkdownExDoc.MarkdownAdapterTest do
  use ExUnit.Case, async: true

  alias MarkdownExDoc.MarkdownAdapter

  test "converts basic markdown to ExDoc HTML AST" do
    markdown = "# Title\n\nText with *emphasis* and **strong**."

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)

    assert ast == [
             {:h1, [], ["Title"], %{}},
             {:p, [],
              [
                "Text with ",
                {:em, [], ["emphasis"], %{}},
                " and ",
                {:strong, [], ["strong"], %{}},
                "."
              ], %{}}
           ]
  end

  test "converts code blocks and links" do
    markdown = """
    ```erlang
    ok.
    ```

    [docs](https://example.com "Docs")
    """

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)

    assert ast == [
             {:pre, [], [{:code, [class: "erlang"], ["ok."], %{}}], %{}},
             {:p, [], [{:a, [href: "https://example.com", title: "Docs"], ["docs"], %{}}], %{}}
           ]
  end
end
