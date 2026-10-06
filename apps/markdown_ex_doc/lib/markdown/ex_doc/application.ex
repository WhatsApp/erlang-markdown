defmodule Markdown.ExDoc.Application do
  @moduledoc false
  use Application

  @impl true
  def start(_type, _args) do
    Makeup.Registry.register_lexer(Markdown.ExDoc.ShellLexer,
      options: [],
      names: ["shell", "console", "sh", "bash", "zsh"],
      extensions: []
    )

    Supervisor.start_link([], strategy: :one_for_one)
  end
end
