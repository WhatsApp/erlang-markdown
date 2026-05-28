defmodule MarkdownExDoc.MixProject do
  use Mix.Project

  @version "0.1.0"

  def project do
    [
      app: :markdown_ex_doc,
      version: @version,
      elixir: "~> 1.19",
      aliases: aliases(),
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
      {:makeup_elixir, "~> 1.0"},
      {:makeup_erlang, "~> 1.0"}
    ]
  end

  defp aliases do
    [
      test: [&prepare_umbrella/1, "test"]
    ]
  end

  defp prepare_umbrella(_args) do
    repo_root = Path.expand("../..", __DIR__)
    load_umbrella_paths(repo_root)

    unless Code.ensure_loaded?(:markdown) do
      compile_umbrella(repo_root)
      load_umbrella_paths(repo_root)
    end
  end

  defp compile_umbrella(repo_root) do
    rebar3 = System.find_executable("rebar3") || Mix.raise("rebar3 is required to run tests")

    Mix.shell().info("Compiling umbrella applications with rebar3")

    {_, status} =
      System.cmd(rebar3, ["compile"],
        cd: repo_root,
        into: IO.stream(:stdio, :line),
        stderr_to_stdout: true
      )

    if status != 0 do
      Mix.raise("rebar3 compile failed before markdown_ex_doc tests")
    end
  end

  defp load_umbrella_paths(repo_root) do
    repo_root
    |> Path.join("_build/default/lib/*/ebin")
    |> Path.wildcard()
    |> Enum.each(&Code.prepend_path/1)
  end
end
