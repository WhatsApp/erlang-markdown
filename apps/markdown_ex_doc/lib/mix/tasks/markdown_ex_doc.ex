defmodule Mix.Tasks.MarkdownExDoc do
  @moduledoc """
  Generate documentation through the local `markdown_ex_doc` fork.

  Invoked by the umbrella `rebar3 ex_doc` provider; not intended for direct
  end-user use.
  """

  use Mix.Task

  @shortdoc "Generate docs via the local markdown_ex_doc fork"

  @impl Mix.Task
  def run(args) do
    prepare_umbrella()
    MarkdownExDoc.CLI.main(args)
  end

  defp prepare_umbrella do
    repo_root = Path.expand("../../../../..", __DIR__)
    load_umbrella_paths(repo_root)

    unless Code.ensure_loaded?(:markdown) do
      compile_umbrella(repo_root)
      load_umbrella_paths(repo_root)
    end
  end

  defp compile_umbrella(repo_root) do
    rebar3 =
      System.find_executable("rebar3") ||
        Mix.raise("rebar3 is required to prepare the umbrella before markdown_ex_doc")

    Mix.shell().info("Compiling umbrella applications with rebar3")

    {_, status} =
      System.cmd(rebar3, ["compile"],
        cd: repo_root,
        into: IO.stream(:stdio, :line),
        stderr_to_stdout: true
      )

    if status != 0 do
      Mix.raise("rebar3 compile failed before markdown_ex_doc")
    end
  end

  defp load_umbrella_paths(repo_root) do
    repo_root
    |> Path.join("_build/default/lib/*/ebin")
    |> Path.wildcard()
    |> Enum.each(&Code.prepend_path/1)
  end
end
