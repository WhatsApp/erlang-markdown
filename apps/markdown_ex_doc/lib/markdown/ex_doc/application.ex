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

    # Match upstream startup so BEAM retrieval and autolinking share a stable
    # reference table owned by the application, rather than a caller process.
    Enum.each([:eex, :ex_unit, :iex, :logger, :mix], &Application.load/1)

    for {app, _, _} <- Application.loaded_applications(),
        match?("makeup_" <> _, Atom.to_string(app)) do
      Application.ensure_all_started(app)
    end

    Supervisor.start_link([Markdown.ExDoc.Refs], strategy: :one_for_one)
  end
end
