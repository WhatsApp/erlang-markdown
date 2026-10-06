defmodule Markdown.ExDoc do
  @moduledoc false

  # Generated documentation reports the upstream release this fork mirrors
  # (see UPSTREAM.md) exactly as that release reports itself, so complete output
  # can match it; the application keeps its own version.
  @producer_version "0.40.4"

  @doc """
  Returns the ExDoc version named in generated documentation.
  """
  @spec version() :: String.t()
  def version, do: @producer_version

  @doc """
  Emits a documentation warning to standard error.

  `stacktrace_info` is a keyword list (`:file`, `:line`, `:module`,
  `:function`) understood by `IO.warn/2`, used to point the warning at the
  offending source location. Mirrors upstream `ExDoc.warn/2` minus the
  global "warnings emitted" tracking, which this fork does not need.
  """
  @spec warn(String.t(), keyword()) :: :ok
  def warn(message, stacktrace_info \\ []) when is_binary(message) do
    IO.warn(message, stacktrace_info)
  end
end
