defmodule Markdown.ExDoc do
  @moduledoc false

  @fallback_version "0.1.0"

  @spec version() :: String.t()
  def version do
    case Application.spec(:markdown_ex_doc, :vsn) do
      nil -> @fallback_version
      vsn -> List.to_string(vsn)
    end
  end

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
