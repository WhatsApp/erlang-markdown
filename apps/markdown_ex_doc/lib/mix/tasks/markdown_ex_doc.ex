defmodule Mix.Tasks.MarkdownExDoc do
  @moduledoc """
  Generate documentation through the local `markdown_ex_doc` fork.

  Invoked by the umbrella `rebar3 markdown_ex_doc` provider; not intended for
  direct end-user use.
  """

  use Mix.Task

  @shortdoc "Generate docs via the local markdown_ex_doc fork"

  @impl Mix.Task
  def run(args) do
    MarkdownExDoc.CLI.main(args)
  end
end
