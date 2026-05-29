defmodule Markdown.ExDoc.Extras do
  @moduledoc false

  alias Markdown.ExDoc.{DocAST, ExtraNode, URLNode, Utils}

  @reserved_filenames ~w(404.html search.html)

  @type build_opts :: [
          app_dir: Path.t() | nil,
          markdown_processor: {module(), keyword()} | module() | nil,
          source_url_pattern:
            (Path.t(), pos_integer() -> String.t() | nil)
            | String.t()
            | nil
        ]

  @doc """
  Build the extras list for the given inputs.

  `inputs` is the value carried by the `:extras` key in `docs.config`. Each
  entry may be:

    * a string / charlist / binary path to a file, or
    * a `{path, opts}` tuple, where `opts` is a keyword list or map carrying
      `title:` / `filename:` overrides (or `url:` for an external link).
  """
  @spec build([term()], build_opts()) :: [ExtraNode.t() | URLNode.t()]
  def build(inputs, opts) when is_list(inputs) do
    extras = Enum.map(inputs, &build_one(&1, opts))
    validate_no_reserved_filenames!(extras)
    validate_no_duplicate_extras!(extras)
    extras
  end

  defp build_one(input, opts) when is_binary(input) or is_list(input) do
    build_one({to_string(input), %{}}, opts)
  end

  defp build_one(input, opts) when is_atom(input) do
    build_one({Atom.to_string(input), %{}}, opts)
  end

  defp build_one({input, kw}, opts) when is_list(kw) do
    build_one({input, Map.new(kw)}, opts)
  end

  defp build_one({input, %{url: _} = entry_opts}, _opts) do
    title = string_field(entry_opts, :title) || to_string(input)
    url = string_field(entry_opts, :url)

    %URLNode{
      id: Utils.text_to_id(title),
      title: title,
      url: url
    }
  end

  defp build_one({input, entry_opts}, opts) when is_map(entry_opts) do
    input = to_string(input)
    app_dir = Keyword.get(opts, :app_dir)
    source_file = string_field(entry_opts, :source) || input
    absolute = resolve_path(source_file, app_dir)

    id =
      string_field(entry_opts, :filename) ||
        input |> filename_to_title() |> Utils.text_to_id()

    {extension, source, ast} = render_source(absolute, opts)

    {title_doc, title_text, ast} =
      case DocAST.extract_title(ast) do
        {:ok, title_inner, rest} -> {title_inner, DocAST.text(title_inner), rest}
        :error -> {nil, nil, ast}
      end

    title =
      string_field(entry_opts, :title) || title_text || filename_to_title(input)

    %ExtraNode{
      id: id,
      title: title,
      title_doc: title_doc || title,
      type: extra_type(extension),
      doc: ast,
      source_doc: source,
      source_path: source_file,
      source_url: source_url(opts[:source_url_pattern], source_file)
    }
  end

  defp render_source(path, opts) do
    extension = path |> Path.extname() |> String.downcase()

    case extension do
      ext when ext in ["", ".txt"] ->
        source = File.read!(path)
        ast = [{:pre, [], ["\n" <> source], %{}}]
        {extension, source, ast}

      ext when ext in [".md", ".livemd", ".cheatmd"] ->
        source = File.read!(path)

        adapter_opts =
          opts
          |> markdown_adapter_opts()
          |> Keyword.put(:file, path)
          |> Keyword.put(:line, 1)

        ast =
          source
          |> DocAST.parse!("text/markdown", adapter_opts)
          |> DocAST.add_ids_to_headers([:h2, :h3])

        {extension, source, ast}

      other ->
        raise ArgumentError,
              "extra file extension not recognized: #{inspect(other)}; " <>
                "supported: .md, .livemd, .cheatmd, .txt (or no extension)"
    end
  end

  defp markdown_adapter_opts(opts) do
    case Keyword.get(opts, :markdown_processor) do
      {_mod, processor_opts} when is_list(processor_opts) -> processor_opts
      _ -> []
    end
  end

  defp resolve_path(path, nil), do: path
  defp resolve_path(path, app_dir), do: Path.expand(path, app_dir)

  defp filename_to_title(input) do
    input |> Path.basename() |> Path.rootname()
  end

  defp extra_type(".cheatmd"), do: :cheatmd
  defp extra_type(".livemd"), do: :livemd
  defp extra_type(_), do: :extra

  defp source_url(nil, _path), do: nil
  defp source_url("", _path), do: nil

  defp source_url(pattern, path) when is_function(pattern, 2), do: pattern.(path, 1)

  defp source_url(pattern, path) when is_binary(pattern) do
    pattern
    |> String.replace("%{path}", path)
    |> String.replace("%{line}", "1")
  end

  defp string_field(%{} = map, key) do
    case Map.get(map, key) do
      nil -> nil
      binary when is_binary(binary) -> binary
      list when is_list(list) -> List.to_string(list)
      atom when is_atom(atom) -> Atom.to_string(atom)
      other -> to_string(other)
    end
  end

  defp validate_no_reserved_filenames!(extras) do
    conflicts =
      extras
      |> Enum.filter(&match?(%ExtraNode{}, &1))
      |> Enum.filter(fn extra -> "#{extra.id}.html" in @reserved_filenames end)

    if conflicts != [] do
      entries =
        Enum.map_join(conflicts, ", ", fn extra ->
          "#{inspect(extra.source_path)} would generate #{extra.id}.html"
        end)

      raise ArgumentError,
            "extra(s) would conflict with built-in pages: #{entries}; " <>
              "rename or set :filename"
    end
  end

  defp validate_no_duplicate_extras!(extras) do
    duplicates =
      extras
      |> Enum.filter(&match?(%ExtraNode{}, &1))
      |> Enum.frequencies_by(fn extra -> {extra.source_path, extra.id} end)
      |> Enum.filter(fn {_, count} -> count > 1 end)

    if duplicates != [] do
      entries = Enum.map_join(duplicates, ", ", fn {{source, _}, _} -> inspect(source) end)
      raise ArgumentError, "duplicate extras: #{entries}"
    end
  end
end
