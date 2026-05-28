defmodule ExDoc.Language do
  @moduledoc false

  # Reduced port of upstream `ExDoc.Language`: only the callbacks exercised by
  # the autolink pass (`ExDoc.Autolink` + `ExDoc.Language.Erlang`) are declared
  # here. Upstream also declares retriever (`module_data/3`, `doc_data/2`),
  # typespec (`autolink_spec/2`, `format_spec/1`) callbacks; those
  # responsibilities live elsewhere in this fork (retriever) or are pending
  # (specs).

  @type spec_ast :: term()

  @doc "Autolinks docs (the `ExDoc.DocAST`)."
  @callback autolink_doc(doc :: term(), opts :: ExDoc.Autolink.t()) :: term()

  @doc "Parses a `string` into a module."
  @callback parse_module(string :: String.t(), mode :: :regular_link | :custom_link) ::
              {:module, module()} | :error

  @doc "Parses a `string` into a possibly remote function reference."
  @callback parse_module_function(string :: String.t()) ::
              {:local, atom()} | {:remote, module(), atom()} | :error

  @doc "Returns a URL for an autoimported function or `nil`."
  @callback try_autoimported_function(
              name :: atom(),
              arity(),
              mode :: :regular_link | :custom_link,
              config :: ExDoc.Autolink.t(),
              original_text :: String.t()
            ) :: String.t() | nil

  @doc "Returns a URL for a built-in type or `nil`."
  @callback try_builtin_type(
              name :: atom(),
              arity(),
              mode :: :regular_link | :custom_link,
              config :: ExDoc.Autolink.t(),
              original_text :: String.t()
            ) :: String.t() | nil

  @doc "Returns the default syntax-highlighting lexer."
  @callback highlight_info() :: %{
              language_name: String.t(),
              lexer: module(),
              opts: keyword()
            }
end
