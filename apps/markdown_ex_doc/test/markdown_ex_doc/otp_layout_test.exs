defmodule MarkdownExDoc.OTPLayoutTest do
  use ExUnit.Case, async: true

  @fixtures Path.expand("../fixtures/otp_layout.json", __DIR__)
  @external_resource @fixtures

  # Exact ExDoc v0.40.4 outputs for OTP anchor and continuation syntax.
  for %{"label" => label, "input" => input, "html" => expected} <-
        :json.decode(File.read!(@fixtures)) do
    test "matches reference layout: #{label}" do
      html =
        unquote(input)
        |> MarkdownExDoc.MarkdownAdapter.to_ast()
        |> Markdown.ExDoc.DocAST.to_html()

      assert html == unquote(expected)
    end
  end
end
