defmodule Markdown.ExDoc.ModuleNode do
  @moduledoc false

  defstruct id: nil,
            title: nil,
            module: nil,
            group: nil,
            deprecated: nil,
            doc: nil,
            source_doc: nil,
            source_format: nil,
            moduledoc_line: nil,
            moduledoc_file: nil,
            source_path: nil,
            source_url: nil,
            docs_groups: [],
            type: nil,
            language: nil,
            annotations: [],
            metadata: %{}
end

defmodule Markdown.ExDoc.DocNode do
  @moduledoc false

  defstruct id: nil,
            name: nil,
            arity: 0,
            defaults: [],
            deprecated: nil,
            doc: nil,
            source_doc: nil,
            type: nil,
            signature: nil,
            source_specs: [],
            specs: [],
            annotations: [],
            group: nil,
            doc_line: nil,
            doc_file: nil,
            source_url: nil
end

defmodule Markdown.ExDoc.DocGroupNode do
  @moduledoc false

  defstruct title: nil, description: nil, doc: nil, docs: []
end

defmodule Markdown.ExDoc.ExtraNode do
  @moduledoc false

  defstruct id: nil,
            title: nil,
            title_doc: nil,
            group: nil,
            type: nil,
            doc: nil,
            source_doc: nil,
            source_path: nil,
            source_url: nil,
            search_data: nil
end

defmodule Markdown.ExDoc.URLNode do
  @moduledoc false

  defstruct id: nil,
            title: nil,
            group: nil,
            url: nil
end
