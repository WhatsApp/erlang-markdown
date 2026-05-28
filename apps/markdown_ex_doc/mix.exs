defmodule MarkdownExDoc.MixProject do
  use Mix.Project

  @version "0.1.0"

  def project do
    [
      app: :markdown_ex_doc,
      version: @version,
      elixir: "~> 1.19"
    ]
  end

  def application do
    [
      extra_applications: [:eex]
    ]
  end
end
