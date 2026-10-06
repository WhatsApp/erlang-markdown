defmodule MarkdownExDoc.OTPCompatibilityTest do
  use ExUnit.Case, async: true

  alias Markdown.ExDoc.DocAST

  @fixture Path.expand("../fixtures/ex_doc_otp_compatibility.json", __DIR__)
  @external_resource @fixture
  @cases @fixture |> File.read!() |> :json.decode() |> Map.fetch!("cases")

  for %{"label" => label, "input" => input, "html" => expected} <- @cases do
    test "matches OTP's ExDoc 0.40.4: #{label}" do
      html =
        unquote(input)
        |> DocAST.parse!("text/markdown", [])
        |> DocAST.highlight(Markdown.ExDoc.Language.Erlang)
        |> DocAST.to_html()

      assert html == unquote(expected)
    end
  end
end
