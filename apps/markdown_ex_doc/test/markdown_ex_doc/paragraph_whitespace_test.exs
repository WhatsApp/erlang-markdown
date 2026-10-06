defmodule MarkdownExDoc.ParagraphWhitespaceTest do
  use ExUnit.Case, async: true

  @fixtures Path.expand("../fixtures/otp_paragraph_whitespace.json", __DIR__)
  @external_resource @fixtures

  # Exact ExDoc v0.40.4 reference bytes, captured from OTP release-note cases
  # and neighboring syntax. No whitespace normalization is applied.
  for %{"label" => label, "input" => input, "html" => expected} <-
        :json.decode(File.read!(@fixtures)) do
    test "matches reference paragraph whitespace: #{label}" do
      html =
        unquote(input)
        |> MarkdownExDoc.MarkdownAdapter.to_ast()
        |> Markdown.ExDoc.DocAST.to_html()

      assert html == unquote(expected)
    end
  end
end
