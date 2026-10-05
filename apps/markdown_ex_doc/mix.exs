defmodule MarkdownExDoc.MixProject do
  use Mix.Project

  @version "0.1.0"

  def project do
    [
      app: :markdown_ex_doc,
      version: @version,
      elixir: "~> 1.20",
      deps: deps()
    ]
  end

  def application do
    [
      extra_applications: [:eex]
    ]
  end

  defp deps do
    [
      {:markdown, path: "../markdown", manager: :rebar3},
      {:makeup_elixir, "~> 1.0"},
      {:makeup_erlang, "~> 1.0"}
    ]
  end
end
