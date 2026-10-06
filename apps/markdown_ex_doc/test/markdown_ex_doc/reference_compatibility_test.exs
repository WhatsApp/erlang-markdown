defmodule MarkdownExDoc.ReferenceCompatibilityTest do
  use ExUnit.Case, async: true

  alias Markdown.ExDoc.DocAST

  @fixture Path.expand("../fixtures/ex_doc_compatibility.json", __DIR__)
  @external_resource @fixture
  @cases @fixture |> File.read!() |> :json.decode() |> Map.fetch!("cases")

  for %{"label" => label, "input" => input, "html" => expected} <- @cases do
    test "matches ExDoc 0.40.4: #{label}" do
      html =
        unquote(input)
        |> DocAST.parse!("text/markdown", [])
        |> DocAST.highlight(Markdown.ExDoc.Language.Erlang)
        |> DocAST.to_html()

      assert html == unquote(expected)
    end
  end

  test "HTML compatibility tokens preserve every source byte" do
    for %{"input" => "```html\n" <> source} <- @cases do
      source = String.trim_trailing(source, "\n```")
      tokens = Makeup.Lexers.HTMLLexer.lex(source, group_prefix: "group")

      actual =
        tokens
        |> Markdown.ExDoc.HTMLTokens.for_ex_doc()
        |> Enum.map(&elem(&1, 2))
        |> IO.iodata_to_binary()

      assert actual == source
    end
  end
end
