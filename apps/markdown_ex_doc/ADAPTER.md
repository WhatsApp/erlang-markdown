# Markdown Adapter Design

`markdown_ex_doc` uses the sibling Erlang `markdown` application directly in
the same BEAM VM.

The adapter target is:

- `MarkdownExDoc.MarkdownAdapter.to_ast/2` implements the `ExDoc.Markdown`
  behaviour expected by upstream ExDoc.
- `MarkdownExDoc.MarkdownAdapter.as_ast/2` may be kept as a compatibility
  helper with the `EarmarkParser.as_ast/2` result shape.
- The parser call is `:markdown.to_mdast(markdown, parse_options)`.
- The adapter converts the returned MDAST records into ExDoc's HTML-AST tuples.

This keeps the production pipeline on one markdown parser. It avoids ports,
NIFs, shelling out, and any secondary CommonMark parser dependency.

