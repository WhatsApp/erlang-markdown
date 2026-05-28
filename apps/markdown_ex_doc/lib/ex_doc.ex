defmodule ExDoc do
  @moduledoc false

  @fallback_version "0.1.0"

  @spec version() :: String.t()
  def version do
    case Application.spec(:markdown_ex_doc, :vsn) do
      nil -> @fallback_version
      vsn -> List.to_string(vsn)
    end
  end
end
