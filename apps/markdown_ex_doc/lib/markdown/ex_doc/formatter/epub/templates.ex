defmodule Markdown.ExDoc.Formatter.EPUB.Templates do
  @moduledoc false

  require EEx

  alias Markdown.ExDoc.DocAST
  alias Markdown.ExDoc.Formatter.EPUB.Assets
  alias Markdown.ExDoc.Formatter.HTML.Templates, as: H

  import Markdown.ExDoc.Utils, only: [h: 1, text_to_id: 1]

  @template_dir Path.expand("templates", __DIR__)

  defp render_doc(ast), do: ast && DocAST.to_html(ast)

  @doc """
  Generated ID for static file.
  """
  def static_file_to_id(static_file) do
    static_file |> Path.basename() |> text_to_id()
  end

  EEx.function_from_file(
    :def,
    :content_template,
    Path.join(@template_dir, "content_template.eex"),
    [:config, :modules, :tasks, :extras, :uuid, :datetime, :static_files],
    trim: true
  )

  EEx.function_from_file(
    :def,
    :module_template,
    Path.join(@template_dir, "module_template.eex"),
    [:config, :module],
    trim: true
  )

  EEx.function_from_file(
    :def,
    :nav_template,
    Path.join(@template_dir, "nav_template.eex"),
    [:config, :modules, :tasks, :extras],
    trim: true
  )

  EEx.function_from_file(
    :def,
    :extra_template,
    Path.join(@template_dir, "extra_template.eex"),
    [:config, :node],
    trim: true
  )

  EEx.function_from_file(
    :def,
    :title_template,
    Path.join(@template_dir, "title_template.eex"),
    [:config],
    trim: true
  )

  EEx.function_from_file(
    :defp,
    :head_template,
    Path.join(@template_dir, "head_template.eex"),
    [:config, :title],
    trim: true
  )

  EEx.function_from_file(
    :defp,
    :nav_grouped_item_template,
    Path.join(@template_dir, "nav_grouped_item_template.eex"),
    [:nodes],
    trim: true
  )

  @template_dir
  |> Path.join("media-types.txt")
  |> File.read!()
  |> String.split("\n", trim: true)
  |> Enum.each(fn line ->
    [extension, media] = String.split(line, ",")

    def media_type("." <> unquote(extension)) do
      unquote(media)
    end
  end)

  def media_type(_arg), do: nil

  defp extra_title(%Markdown.ExDoc.ExtraNode{title_doc: title_doc})
       when not is_nil(title_doc) and not is_binary(title_doc) do
    DocAST.to_html(title_doc)
  end

  defp extra_title(%Markdown.ExDoc.ExtraNode{title: title}), do: h(title)
end
