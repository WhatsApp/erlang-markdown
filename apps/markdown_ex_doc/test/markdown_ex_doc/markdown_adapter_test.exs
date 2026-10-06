defmodule MarkdownExDoc.MarkdownAdapterTest do
  use ExUnit.Case, async: true

  alias MarkdownExDoc.MarkdownAdapter

  test "converts basic markdown to ExDoc HTML AST" do
    markdown = "# Title\n\nText with *emphasis* and **strong**."

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)

    assert ast == [
             {:h1, [], ["Title"], %{}},
             {:p, [],
              [
                "Text with ",
                {:em, [], ["emphasis"], %{}},
                " and ",
                {:strong, [], ["strong"], %{}},
                "."
              ], %{}}
           ]
  end

  test "converts code blocks and links" do
    markdown = """
    ```erlang
    ok.
    ```

    [docs](https://example.com "Docs")
    """

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)

    assert ast == [
             {:pre, [], [{:code, [class: "erlang"], ["ok."], %{}}], %{}},
             {:p, [], [{:a, [href: "https://example.com", title: "Docs"], ["docs"], %{}}], %{}}
           ]
  end

  test "tags inline code spans with class=\"inline\" (EarmarkParser parity)" do
    assert {:ok, ast, []} = MarkdownAdapter.as_ast("Call `foo/1` now.")

    assert ast == [
             {:p, [], ["Call ", {:code, [class: "inline"], ["foo/1"], %{}}, " now."], %{}}
           ]
  end

  test "normalizes inline code whitespace as ExDoc does" do
    for input <- ["`{ok,\nContext}`", "`{ok,\r\nContext}`", "`  {ok,   Context}  `"] do
      assert {:ok, [{:p, [], [{:code, [class: "inline"], ["{ok, Context}"], %{}}], %{}}], []} =
               MarkdownAdapter.as_ast(input)
    end
  end

  test "retains spaces following the first list marker separator" do
    for {input, expected} <- [
          {"-   a\n- b", "<ul><li>  a</li><li>b</li></ul>"},
          {"12.   text", "<ol start=\"12\"><li>  text</li></ol>"},
          {"> -   a", "<blockquote><ul><li>  a</li></ul></blockquote>"},
          {"-   **text**", "<ul><li>  <strong>text</strong></li></ul>"},
          {"-   a\n\n-   b", "<ul><li><p>  a</p></li><li><p>  b</p></li></ul>"},
          {"é\n\n-   λ", "<p>é</p><ul><li>  λ</li></ul>"}
        ] do
      assert {:ok, ast, []} = MarkdownAdapter.as_ast(input)
      assert Markdown.ExDoc.DocAST.to_html(ast) == expected
    end
  end

  test "converts GFM strikethrough to <del>" do
    assert {:ok, ast, []} = MarkdownAdapter.as_ast("~~gone~~")

    assert ast == [
             {:p, [], [{:del, [], ["gone"], %{}}], %{}}
           ]
  end

  test "rewrites inline and flow math back to source notation" do
    inline = "Use $x + y$ here."

    assert {:ok, inline_ast, []} = MarkdownAdapter.as_ast(inline)
    assert inline_ast == [{:p, [], ["Use ", "$x + y$", " here."], %{}}]

    flow = """
    $$
    a^2 + b^2 = c^2
    $$
    """

    assert {:ok, flow_ast, []} = MarkdownAdapter.as_ast(flow)
    assert flow_ast == ["$$\na^2 + b^2 = c^2\n$$"]
  end

  test "converts GFM tables with thead/tbody and alignment styles" do
    markdown = """
    | left | center | right | none |
    | :--- | :----: | ----: | ---- |
    | a    | b      | c     | d    |
    """

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)

    assert ast == [
             {:table, [],
              [
                {:thead, [],
                 [
                   {:tr, [],
                    [
                      {:th, [style: "text-align: left;"], ["left"], %{}},
                      {:th, [style: "text-align: center;"], ["center"], %{}},
                      {:th, [style: "text-align: right;"], ["right"], %{}},
                      {:th, [style: "text-align: left;"], ["none"], %{}}
                    ], %{}}
                 ], %{}},
                {:tbody, [],
                 [
                   {:tr, [],
                    [
                      {:td, [style: "text-align: left;"], ["a"], %{}},
                      {:td, [style: "text-align: center;"], ["b"], %{}},
                      {:td, [style: "text-align: right;"], ["c"], %{}},
                      {:td, [style: "text-align: left;"], ["d"], %{}}
                    ], %{}}
                 ], %{}}
              ], %{}}
           ]
  end

  test "preserves task list items with checked class" do
    markdown = """
    - [x] done
    - [ ] todo
    """

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)

    assert [{:ul, [], items, %{}}] = ast
    assert [first, second] = items
    assert {:li, [class: "checked"], _, %{}} = first
    assert {:li, [class: "unchecked"], _, %{}} = second
  end

  test "renders tight list items without paragraph wrappers" do
    markdown = """
    - [Block quote](markdown_construct_block_quote.html)
    - List item
    """

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)

    assert ast == [
             {:ul, [],
              [
                {:li, [],
                 [
                   {:a, [href: "markdown_construct_block_quote.html"], ["Block quote"], %{}}
                 ], %{}},
                {:li, [], ["List item"], %{}}
              ], %{}}
           ]
  end

  test "keeps paragraph wrappers in loose list items" do
    markdown = """
    - Block quote

    - List item
    """

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)

    assert ast == [
             {:ul, [],
              [
                {:li, [], [{:p, [], ["Block quote"], %{}}], %{}},
                {:li, [], [{:p, [], ["List item"], %{}}], %{}}
              ], %{}}
           ]
  end

  test "applies block inline attribute lists to lists" do
    markdown = """
    1. one
    2. two
    {:style="list-style: lower-latin"}
    """

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)

    assert ast == [
             {:ol, [style: "list-style: lower-latin"],
              [
                {:li, [], ["one"], %{}},
                {:li, [], ["two"], %{}}
              ], %{}}
           ]
  end

  test "applies block inline attribute lists from mdast annotations" do
    markdown = """
    text
    {:#pid .lead}
    """

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)

    assert ast == [
             {:p, [class: "lead", id: "pid"], ["text"], %{}}
           ]
  end

  test "applies span inline attribute lists from mdast annotations" do
    assert {:ok, ast, []} = MarkdownAdapter.as_ast("`code`{:#cid .custom}")

    assert ast == [
             {:p, [], [{:code, [class: "inline custom", id: "cid"], ["code"], %{}}], %{}}
           ]
  end

  test "applies trailing inline attribute lists to preceding inline elements" do
    markdown = "- **`'after'`**{: #tag-t-phase-after } - After parsing\n"

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)

    assert ast == [
             {:ul, [],
              [
                {:li, [],
                 [
                   {:strong, [id: "tag-t-phase-after"],
                    [{:code, [class: "inline"], ["'after'"], %{}}], %{}},
                   " - After parsing"
                 ], %{}}
              ], %{}}
           ]
  end

  test "preserves raw HTML pass-through" do
    markdown = "<div class=\"x\">raw</div>"

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)
    assert ast == ["<div class=\"x\">raw</div>"]
  end

  test "preserves HTML comments as comment nodes" do
    assert {:ok, ast, []} = MarkdownAdapter.as_ast("<!-- keep me -->")

    assert ast == [{:comment, [], [" keep me "], %{comment: true}}]
  end

  test "converts ExDoc admonition blockquotes to sections" do
    markdown = """
    > #### Warning {: .warning}
    > Be careful.
    """

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)

    assert ast == [
             {:section, [role: "note", class: "admonition warning"],
              [
                {:h4, [class: "admonition-title warning"], ["Warning"], %{}},
                {:p, [], ["Be careful."], %{}}
              ], %{}}
           ]
  end

  test "marks Livebook output code blocks" do
    markdown = """
    <!-- livebook:{"output":true} -->
    ```elixir
    IO.puts(1)
    ```
    """

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)

    assert ast == [
             {:pre, [], [{:code, [class: "elixir output"], ["IO.puts(1)"], %{}}], %{}}
           ]
  end

  test "resolves reference-style links and images" do
    markdown = """
    [label][id] ![alt][img]

    [id]: https://example.com "Title"
    [img]: https://example.com/image.png "Image"
    """

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)

    assert ast == [
             {:p, [],
              [
                {:a, [href: "https://example.com", title: "Title"], ["label"], %{}},
                " ",
                {:img, [src: "https://example.com/image.png", alt: "alt", title: "Image"], [],
                 %{}}
              ], %{}}
           ]
  end

  test "renders footnote reference and skips link definition" do
    markdown = """
    Body[^a] text.

    [^a]: footnote text.

    [refsink]: https://example.com
    """

    assert {:ok, ast, []} = MarkdownAdapter.as_ast(markdown)

    paragraph = Enum.find(ast, &match?({:p, _, _, _}, &1))
    assert {:p, [], children, %{}} = paragraph

    assert Enum.any?(children, fn
             {:a, [href: "#fn:a", id: "fnref:a", class: "footnote", title: "see footnote"], ["a"],
              %{}} ->
               true

             _ ->
               false
           end)

    footnote_section =
      Enum.find(ast, &match?({:section, [class: "footnote-definition", id: "fn:a"], _, %{}}, &1))

    assert footnote_section

    refute Enum.any?(ast, fn
             {tag, _, _, _} when tag in [:p] ->
               # the link reference paragraph contains the bare URL text now, but
               # the link-definition itself must NOT appear as its own block
               false

             other ->
               # link definitions are not block-level visual nodes
               match?({:link_definition, _, _, _}, other)
           end)
  end
end
