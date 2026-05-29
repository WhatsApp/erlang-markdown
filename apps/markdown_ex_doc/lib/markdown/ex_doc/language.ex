defmodule Markdown.ExDoc.Language do
  @moduledoc false

  # Reduced port of upstream `ExDoc.Language`: only the callbacks exercised by
  # the autolink pass (`Markdown.ExDoc.Autolink` + `Markdown.ExDoc.Language.Erlang`) are declared
  # here. Upstream also declares retriever (`module_data/3`, `doc_data/2`),
  # typespec autolinking (`autolink_spec/2`), and spec formatting are declared here.

  @type spec_ast :: term()

  @doc "Autolinks docs (the `Markdown.ExDoc.DocAST`)."
  @callback autolink_doc(doc :: term(), opts :: Markdown.ExDoc.Autolink.t()) :: term()

  @doc "Autolinks a spec or type declaration."
  @callback autolink_spec(spec_ast(), Markdown.ExDoc.Autolink.t()) :: iodata()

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
              config :: Markdown.ExDoc.Autolink.t(),
              original_text :: String.t()
            ) :: String.t() | nil

  @doc "Returns a URL for a built-in type or `nil`."
  @callback try_builtin_type(
              name :: atom(),
              arity(),
              mode :: :regular_link | :custom_link,
              config :: Markdown.ExDoc.Autolink.t(),
              original_text :: String.t()
            ) :: String.t() | nil

  @doc "Returns the default syntax-highlighting lexer."
  @callback highlight_info() :: %{
              language_name: String.t(),
              lexer: module(),
              opts: keyword()
            }

  @doc "Returns the Erlang attribute rendered before a spec or type declaration."
  @callback format_spec_attribute(Markdown.ExDoc.DocNode.t()) :: String.t()

  @doc "Formats a spec or type declaration without the leading attribute."
  @callback format_spec(spec_ast()) :: String.t()
end
