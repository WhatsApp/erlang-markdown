defmodule Markdown.ExDoc.Language.Erlang do
  @moduledoc false

  @behaviour Markdown.ExDoc.Language

  # Autolink-focused port of upstream `ExDoc.Language.Erlang`. This fork retrieves
  # modules/docs in `Markdown.ExDoc.Retriever` (not via `module_data/3` + `doc_data/2`),
  # so only the autolink, highlighting, and spec-formatting callbacks are mirrored here.

  alias Markdown.ExDoc.{Autolink, Refs}

  @impl true
  def autolink_doc(ast, %Autolink{} = config) do
    true = config.language == __MODULE__

    config = %{config | force_module_prefix: true}
    walk_doc(ast, config)
  end

  @impl true
  def autolink_spec(nil, _config), do: nil

  def autolink_spec(ast, %Autolink{} = config) do
    {name, anno, quoted} =
      case ast do
        {:attribute, anno, kind, {mfa, specs}} when kind in [:spec, :callback, :macrocallback] ->
          {mn, name} =
            case mfa do
              {name, _arity} -> {name, name}
              {module, name, _arity} -> {{module, name}, name}
            end

          {mn, anno, Enum.map(specs, &Code.Typespec.spec_to_quoted(name, &1))}

        {:attribute, anno, kind, spec} when kind in [:type, :opaque, :nominal] ->
          {name, _definition, _args} = spec
          {name, anno, Code.Typespec.type_to_quoted(spec)}
      end

    formatted = format_spec(ast)
    config = %{config | file: anno_file(anno), line: anno_line(anno)}
    autolink_spec(quoted, name, formatted, config)
  end

  ## Autolink

  defp walk_doc(list, config) when is_list(list) do
    Enum.map(list, &walk_doc(&1, config))
  end

  defp walk_doc(binary, _) when is_binary(binary) do
    binary
  end

  defp walk_doc({:pre, _, _, _} = ast, _config) do
    ast
  end

  defp walk_doc({:code, attrs, [code], meta} = ast, config) when is_binary(code) do
    config = %{config | line: meta[:line]}

    case Autolink.url(code, :regular_link, config) do
      url when is_binary(url) ->
        code =
          code
          |> remove_prefix()
          |> remove_fragment()

        {:a, [href: url], [{:code, attrs, [code], meta}], %{}}

      _ ->
        ast
    end
  end

  defp walk_doc({:a, attrs, inner, meta} = ast, config) do
    case attrs[:rel] do
      "https://erlang.org/doc/link/seeerl" ->
        {fragment, url} = extract_fragment(attrs[:href] || "", "#")

        case String.split(url, ":") do
          [module] ->
            walk_doc({:a, [href: "`m:#{maybe_quote(module)}#{fragment}`"], inner, meta}, config)

          [app, module] ->
            inner = strip_app(inner, app)
            walk_doc({:a, [href: "`m:#{maybe_quote(module)}#{fragment}`"], inner, meta}, config)

          _ ->
            warn_ref(attrs[:href], config)
            inner
        end

      "https://erlang.org/doc/link/seemfa" ->
        {prefix, url} =
          case String.split(attrs[:href], "Module:") do
            [url] ->
              {"", url}

            [left, right] ->
              {"c:", left <> right}
          end

        {mfa, inner} =
          case String.split(url, ":") do
            [mfa] ->
              {mfa, inner}

            [app, mfa] ->
              {mfa, strip_app(inner, app)}
          end

        walk_doc({:a, [href: "`#{prefix}#{fixup(mfa)}`"], inner, meta}, config)

      "https://erlang.org/doc/link/seetype" ->
        {type, inner} =
          case String.split(attrs[:href], ":") do
            [type] ->
              {type, inner}

            [app, type] ->
              {type, strip_app(inner, app)}
          end

        type =
          case String.split(type, "(") do
            [type] ->
              type

            [type, _] ->
              type <> "/0"
          end

        walk_doc({:a, [href: "`t:#{fixup(type)}`"], inner, meta}, config)

      "https://erlang.org/doc/link/" <> see ->
        warn_ref(attrs[:href] <> " (#{see})", %{config | id: nil})
        inner

      _ ->
        case Autolink.custom_link(attrs, config) do
          :remove_link ->
            remove_link(ast)

          nil ->
            ast

          url ->
            {:a, Keyword.put(attrs, :href, url), inner, meta}
        end
    end
  end

  defp walk_doc({tag, attrs, ast, meta}, config) do
    {tag, attrs, walk_doc(ast, config), meta}
  end

  defp remove_link({:a, _attrs, inner, _meta}) do
    inner
  end

  defp remove_prefix("c:" <> rest), do: rest
  defp remove_prefix("m:" <> rest), do: rest
  defp remove_prefix("t:" <> rest), do: rest
  defp remove_prefix("\\" <> rest), do: rest
  defp remove_prefix(rest), do: rest

  defp remove_fragment(string) do
    string |> String.split("#") |> hd()
  end

  defp extract_fragment(url, prefix) do
    case String.split(url, "#", parts: 2) do
      [url] -> {"", url}
      [url, fragment] -> {prefix <> fragment, url}
    end
  end

  defp fixup(mfa) do
    {m, fa} =
      case String.split(mfa, "#") do
        ["", mfa] ->
          {"", mfa}

        [m, fa] ->
          {"#{maybe_quote(m)}:", fa}
      end

    [f, a] = String.split(fa, "/")
    m <> maybe_quote(f) <> "/" <> a
  end

  defp maybe_quote(m) do
    to_string(:io_lib.write_atom(String.to_atom(m)))
  end

  defp strip_app([{:code, attrs, [code], meta}], app) do
    [{:code, attrs, List.wrap(strip_app(code, app)), meta}]
  end

  defp strip_app(code, app) when is_binary(code) do
    List.wrap(String.trim_leading(code, "//#{app}/"))
  end

  defp strip_app(other, _app) do
    List.wrap(other)
  end

  defp warn_ref(href, config) do
    message = "invalid reference: #{href}"
    nil = config.id
    Autolink.maybe_warn(config, message, nil, %{})
  end

  defp final_url({kind, name, arity}, _config) do
    Autolink.fragment(kind, name, arity)
  end

  defp final_url({kind, module, name, arity}, config) do
    tool = Autolink.tool(module, config)
    Autolink.app_module_url(tool, module, Autolink.fragment(kind, name, arity), config)
  end

  @impl true
  def highlight_info do
    %{
      language_name: "erlang",
      lexer: Makeup.Lexers.ErlangLexer,
      opts: []
    }
  end

  @impl true
  def format_spec_attribute(%{type: :callback}), do: "-callback"
  def format_spec_attribute(%{type: :macrocallback}), do: "-macrocallback"
  def format_spec_attribute(%{type: :opaque}), do: "-opaque"
  def format_spec_attribute(%{type: :nominal}), do: "-nominal"
  def format_spec_attribute(%{type: :type}), do: "-type"
  def format_spec_attribute(_node), do: "-spec"

  @impl true
  def format_spec({:attribute, _anno, kind, _spec} = ast) do
    # Match upstream ExDoc's effective width. We render the attribute in its own
    # span, but the Erlang pretty-printer still needs to account for it when
    # deciding where continuation lines belong.
    offset = byte_size(Atom.to_string(kind)) + 2

    spec =
      ast
      |> :erl_pp.attribute(linewidth: 98 + offset)
      |> IO.chardata_to_string()
      |> String.trim()
      |> String.trim_leading("-#{kind} ")

    if kind == :opaque, do: String.replace(spec, ~r/ ::.*$/s, ""), else: spec
  end

  # Traverses quoted and formatted typespec ASTs, replacing type references with
  # links while preserving the Erlang pretty-printer's original text layout.
  defp autolink_spec(quoted, name, formatted, config) do
    acc =
      for quoted <- List.wrap(quoted) do
        {_quoted, acc} =
          Macro.prewalk(quoted, [], fn
            {{:., _, [module, name]}, _, args}, acc ->
              {{:t, [], args}, [{pp({module, name}), {module, name, length(args)}} | acc]}

            {name, _, _}, acc when name in [:<<>>, :..] ->
              {nil, acc}

            {op, _, [int]}, acc when is_integer(int) and op in [:+, :-] ->
              {nil, acc}

            {:->, _, [[{name, _, _}], {:any, _, _}]} = node, acc when name == :... ->
              if Version.match?(System.version(), ">= 1.18.0-rc") do
                {node, acc}
              else
                {nil, acc}
              end

            {:field_type, _, [name, {{:., _, [record_module, record_type]}, _, args}]}, acc ->
              {{name, [], args},
               [
                 {pp({record_module, record_type}), {record_module, record_type, length(args)}}
                 | acc
               ]}

            {:field_type, _, [name, type]}, acc when is_atom(name) ->
              {[type], acc}

            {name, _, args} = ast, acc when is_atom(name) and is_list(args) ->
              arity = length(args)

              cond do
                name == :record and args != [] and acc != [] ->
                  {ast, acc}

                name in [:"::", :when, :%{}, :{}, :|, :->, :..., :fun] ->
                  {ast, acc}

                name in [:required, :optional] and arity == 1 ->
                  {ast, acc}

                true ->
                  {ast, [{pp(name), {name, arity}} | acc]}
              end

            other, acc ->
              {other, acc}
          end)

        acc
        |> Enum.reverse()
        |> Enum.drop(1)
      end
      |> Enum.concat()

    put_stack(acc)

    name = pp(name)
    formatted = trim_name(formatted, name)
    formatted = replace(formatted, acc, config)
    name <> formatted
  end

  defp trim_name(string, name) do
    name_size = byte_size(name)
    binary_part(string, name_size, byte_size(string) - name_size)
  end

  defp replace(formatted, [], _config), do: formatted

  defp replace(formatted, acc, config) do
    String.replace(formatted, Enum.map(acc, &"#{elem(&1, 0)}("), fn string ->
      string = String.trim_trailing(string, "(")

      ref =
        case get_stack() do
          [{^string, ref} | tail] ->
            put_stack(tail)
            ref

          _ ->
            Autolink.maybe_warn(
              config,
              "internal inconsistency when processing #{inspect(formatted)}",
              nil,
              nil
            )
        end

      what =
        case config.current_kfa do
          {:function, _name, _arity} -> :spec
          {kind, _name, _arity} -> kind
          nil -> :spec
        end

      url =
        case ref do
          {name, arity} ->
            ref = {:type, config.current_module, name, arity}
            visibility = Refs.get_visibility(ref)

            cond do
              config.skip_code_autolink_to.("t:#{name}/#{arity}") ->
                nil

              visibility == :public ->
                final_url({:type, name, arity}, config)

              :erl_internal.is_type(name, arity) ->
                final_url({:type, :erlang, name, arity}, config)

              true ->
                Autolink.maybe_warn(
                  config,
                  "#{what} references type \"#{name}/#{arity}\" but it is " <>
                    Autolink.format_visibility(visibility, :type),
                  nil,
                  nil
                )

                nil
            end

          {module, name, arity} ->
            ref = {:type, module, name, arity}
            visibility = Refs.get_visibility(ref)

            cond do
              config.skip_code_autolink_to.("t:#{module}:#{name}/#{arity}") ->
                nil

              visibility == :public ->
                final_url(ref, config)

              true ->
                Autolink.maybe_warn(
                  config,
                  "#{what} references type \"#{module}:#{name}/#{arity}\" but it is " <>
                    Autolink.format_visibility(visibility, :type),
                  nil,
                  nil
                )

                nil
            end
        end

      if url do
        ~s|<a href="#{url}">#{string}</a>(|
      else
        string <> "("
      end
    end)
  end

  defp put_stack(items) do
    Process.put({__MODULE__, :stack}, items)
  end

  defp get_stack do
    Process.get({__MODULE__, :stack})
  end

  defp pp(:fun), do: "fun"

  defp pp(name) when is_atom(name) do
    :io_lib.format("~p", [name]) |> IO.iodata_to_binary()
  end

  defp pp({module, name}) when is_atom(module) and is_atom(name) do
    :io_lib.format("~p:~p", [module, name]) |> IO.iodata_to_binary()
  end

  defp anno_line(line) when is_integer(line), do: abs(line)

  defp anno_line(anno) do
    anno
    |> :erl_anno.line()
    |> abs()
  end

  defp anno_file(anno) do
    anno
    |> :erl_anno.file()
    |> file_to_string()
  end

  defp file_to_string(:undefined), do: nil
  defp file_to_string(nil), do: nil
  defp file_to_string(file) when is_binary(file), do: file
  defp file_to_string(file), do: to_string(file)

  @impl true
  def parse_module_function(string) do
    case String.split(string, ":") do
      [module_string, function_string] ->
        with {:module, module} <- parse_module(module_string, :custom_link),
             {:function, function} <- parse_function(function_string) do
          {:remote, module, function}
        end

      [function_string] ->
        with {:function, function} <- parse_function(function_string) do
          {:local, function}
        end

      _ ->
        :error
    end
  end

  defp parse_function(string) do
    with {:ok, toks, _} <- :erl_scan.string(String.to_charlist("fun #{string}/0.")),
         {:ok, [{:fun, _, {:function, name, _arity}}]} <- :erl_parse.parse_exprs(toks) do
      {:function, name}
    else
      _ ->
        :error
    end
  end

  @impl true
  def try_autoimported_function(name, arity, mode, %Autolink{} = config, original_text) do
    if :erl_internal.bif(name, arity) do
      Autolink.remote_url({:function, :erlang, name, arity}, config, original_text,
        warn?: false,
        mode: mode
      )
    end
  end

  @impl true
  def try_builtin_type(name, arity, mode, %Autolink{} = config, original_text) do
    if :erl_internal.is_type(name, arity) do
      Autolink.remote_url({:type, :erlang, name, arity}, config, original_text,
        warn?: false,
        mode: mode
      )
    end
  end

  @impl true
  def parse_module(string, _mode) do
    case :erl_scan.string(String.to_charlist(string)) do
      {:ok, [{:atom, _, module}], _} when is_atom(module) ->
        {:module, module}

      _ ->
        :error
    end
  end
end
