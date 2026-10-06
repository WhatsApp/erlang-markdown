defmodule Markdown.ExDoc.AutolinkTest do
  # async: false — the autolink pass uses the global `Markdown.ExDoc.Refs` ETS table.
  use ExUnit.Case, async: false

  alias Markdown.ExDoc.{Autolink, Autolinker, DocNode, ModuleNode, Refs}

  @erlang Markdown.ExDoc.Language.Erlang

  setup do
    ensure_refs_started()
    Refs.clear()
    :ok
  end

  defp ensure_refs_started(retries \\ 10)

  defp ensure_refs_started(0), do: :ok

  defp ensure_refs_started(retries) do
    case Refs.start_link([]) do
      {:ok, _} ->
        :ok

      {:error, {:already_started, pid}} ->
        if :ets.whereis(Refs) == :undefined do
          ref = Process.monitor(pid)

          receive do
            {:DOWN, ^ref, :process, ^pid, _reason} -> :ok
          after
            20 -> Process.demonitor(ref, [:flush])
          end

          ensure_refs_started(retries - 1)
        else
          :ok
        end
    end
  end

  # The dependency's own modules are compiled with EEP-59 docs and loadable in
  # the test VM, so `Markdown.ExDoc.Refs` resolves real visibility for them.
  defp config(current_module, overrides \\ []) do
    base = %Autolink{
      current_module: current_module,
      module_id: Atom.to_string(current_module),
      language: @erlang,
      apps: [:markdown],
      file: "nofile",
      warnings: :send
    }

    struct!(base, overrides)
  end

  defp inline(code), do: [{:p, [], [{:code, [], [code], %{}}], %{}}]

  defp spec_form(source) do
    source = String.to_charlist(source)
    {:ok, tokens, _end_line} = :erl_scan.string(source)
    {:ok, form} = :erl_parse.parse_form(tokens)
    form
  end

  describe "autolink_doc/2 inline code references" do
    test "autolinks a local function to a same-page fragment" do
      assert @erlang.autolink_doc(inline("default/0"), config(:markdown_options)) ==
               [
                 {:p, [], [{:a, [href: "#default/0"], [{:code, [], ["default/0"], %{}}], %{}}],
                  %{}}
               ]
    end

    test "autolinks a remote function in the same app to a sibling module page" do
      assert @erlang.autolink_doc(
               inline("markdown_options:default/0"),
               config(:markdown_line_ending)
             ) ==
               [
                 {:p, [],
                  [
                    {:a, [href: "markdown_options.html#default/0"],
                     [{:code, [], ["markdown_options:default/0"], %{}}], %{}}
                  ], %{}}
               ]
    end

    test "autolinks a local type reference (t: prefix)" do
      assert @erlang.autolink_doc(inline("t:t/0"), config(:markdown_options)) ==
               [{:p, [], [{:a, [href: "#t:t/0"], [{:code, [], ["t/0"], %{}}], %{}}], %{}}]
    end

    test "autolinks a local callback reference (c: prefix)" do
      assert @erlang.autolink_doc(inline("c:id/0"), config(:markdown_extension)) ==
               [{:p, [], [{:a, [href: "#c:id/0"], [{:code, [], ["id/0"], %{}}], %{}}], %{}}]
    end

    test "autolinks a module reference (m: prefix), stripping the prefix from the text" do
      assert @erlang.autolink_doc(inline("m:markdown_options"), config(:markdown_line_ending)) ==
               [
                 {:p, [],
                  [
                    {:a, [href: "markdown_options.html"],
                     [{:code, [], ["markdown_options"], %{}}], %{}}
                  ], %{}}
               ]
    end

    test "autolinks an autoimported BIF to the Erlang docs" do
      assert @erlang.autolink_doc(inline("is_atom/1"), config(:markdown_options)) ==
               [
                 {:p, [],
                  [
                    {:a, [href: "https://www.erlang.org/doc/apps/erts/erlang.html#is_atom/1"],
                     [{:code, [], ["is_atom/1"], %{}}], %{}}
                  ], %{}}
               ]
    end

    test "autolinks an OTP remote function to the Erlang docs" do
      assert @erlang.autolink_doc(inline("lists:reverse/1"), config(:markdown_options)) ==
               [
                 {:p, [],
                  [
                    {:a, [href: "https://www.erlang.org/doc/apps/stdlib/lists.html#reverse/1"],
                     [{:code, [], ["lists:reverse/1"], %{}}], %{}}
                  ], %{}}
               ]
    end

    test "leaves an unresolved reference unlinked under a regular link" do
      ast = inline("does_not_exist/9")
      assert @erlang.autolink_doc(ast, config(:markdown_options)) == ast
      refute_received {:warn, _, _}
    end

    test "leaves a bare module name unlinked (force_module_prefix)" do
      ast = inline("markdown_options")
      assert @erlang.autolink_doc(ast, config(:markdown_options)) == ast
    end

    test "does not autolink code inside pre blocks" do
      ast = {:pre, [], [{:code, [], ["default/0"], %{}}], %{}}
      assert @erlang.autolink_doc(ast, config(:markdown_options)) == ast
    end
  end

  describe "custom links" do
    test "uses package subdomains for external module and extra links" do
      config = config(:markdown_options)

      assert Autolink.app_module_url(:ex_doc, Makeup.Lexers.ErlangLexer, config) ==
               "https://makeup-erlang.hexdocs.pm/Makeup.Lexers.ErlangLexer.html#content"

      assert Autolink.url("e:makeup_erlang:README.md#intro", :custom_link, config) ==
               "https://makeup-erlang.hexdocs.pm/README.html#intro"
    end

    test "keeps explicit dependency URLs for module and extra links" do
      config = config(:markdown_options, deps: [makeup_erlang: "https://docs.example/erlang/"])

      assert Autolink.app_module_url(:ex_doc, Makeup.Lexers.ErlangLexer, config) ==
               "https://docs.example/erlang/Makeup.Lexers.ErlangLexer.html#content"

      assert Autolink.url("e:makeup_erlang:README.md#intro", :custom_link, config) ==
               "https://docs.example/erlang/README.html#intro"
    end

    test "removes and warns on an undefined custom reference" do
      assert Autolink.url("does_not_exist/9", :custom_link, config(:markdown_options)) ==
               :remove_link

      assert_received {:warn, message, _}
      assert message =~ ~s[references function "does_not_exist/9"]
      assert message =~ "undefined or private"
    end

    test "resolves a backtick-wrapped href to a fragment" do
      assert Autolink.custom_link([href: "`default/0`"], config(:markdown_options)) ==
               "#default/0"
    end
  end

  describe "autolink_spec/2" do
    test "autolinks remote types in function specs" do
      spec =
        spec_form("""
        -spec before_frontmatter(Tokenizer) -> {Tokenizer, State}
            when Tokenizer :: markdown_tokenizer:t(), State :: markdown_state:t().
        """)

      assert @erlang.autolink_spec(spec, config(:markdown_construct_document)) ==
               "before_frontmatter(Tokenizer) -> {Tokenizer, State}\n" <>
                 "                            when Tokenizer :: " <>
                 ~s|<a href="markdown_tokenizer.html#t:t/0">markdown_tokenizer:t</a>(), | <>
                 "State :: " <>
                 ~s|<a href="markdown_state.html#t:t/0">markdown_state:t</a>().|
    end

    test "autolinks local and builtin types in type declarations" do
      Refs.insert([
        {{:module, :spec_link_module}, :public},
        {{:type, :spec_link_module, :status, 0}, :public}
      ])

      spec = spec_form("-type result() :: status() | binary().")

      assert @erlang.autolink_spec(spec, config(:spec_link_module)) ==
               ~s|result() :: <a href="#t:status/0">status</a>() | <>
                 ~s[| <a href="https://www.erlang.org/doc/apps/erts/erlang.html#t:binary/0">binary</a>().]
    end

    test "warns on unresolved spec links without source file metadata" do
      spec = spec_form("-spec value() -> missing_module:t().")

      assert @erlang.autolink_spec(spec, config(:spec_link_module, file: nil)) ==
               "value() -> missing_module:t()."

      assert_received {:warn, message, file: "nofile", line: 1}
      assert message =~ ~s[references type "missing_module:t/0"]
    end
  end

  describe "parsing helpers" do
    test "kind/1 classifies prefixes" do
      assert Autolink.kind("c:foo") == {:callback, "foo"}
      assert Autolink.kind("t:foo") == {:type, "foo"}
      assert Autolink.kind("foo") == {:function, "foo"}
    end

    test "fragment/3 builds anchors per kind" do
      assert Autolink.fragment(:function, :foo, 1) == "#foo/1"
      assert Autolink.fragment(:type, :foo, 0) == "#t:foo/0"
      assert Autolink.fragment(:callback, :foo, 2) == "#c:foo/2"
    end

    test "parse_module_function/1 splits local and remote references" do
      assert @erlang.parse_module_function("foo") == {:local, :foo}
      assert @erlang.parse_module_function("lists:reverse") == {:remote, :lists, :reverse}
    end
  end

  describe "Autolinker.run/3 pass" do
    test "autolinks module and doc-entry docs in place" do
      module = %ModuleNode{
        id: "markdown_options",
        module: :markdown_options,
        doc: inline("default/0"),
        docs_groups: [
          %Markdown.ExDoc.DocGroupNode{
            title: "Functions",
            docs: [
              %DocNode{
                id: "gfm/0",
                name: :gfm,
                arity: 0,
                type: :function,
                doc: inline("gfm/0")
              }
            ]
          }
        ]
      }

      assert {[linked], []} = Autolinker.run([module], [], %{proglang: :erlang})

      assert linked.doc ==
               [
                 {:p, [], [{:a, [href: "#default/0"], [{:code, [], ["default/0"], %{}}], %{}}],
                  %{}}
               ]

      [entry] = Enum.flat_map(linked.docs_groups, & &1.docs)

      assert entry.doc ==
               [{:p, [], [{:a, [href: "#gfm/0"], [{:code, [], ["gfm/0"], %{}}], %{}}], %{}}]
    end

    test "passes documents through unchanged for non-erlang proglang" do
      module = %ModuleNode{id: "x", module: :markdown_options, doc: inline("default/0")}
      assert {[unchanged], []} = Autolinker.run([module], [], %{proglang: :elixir})
      assert unchanged.doc == inline("default/0")
    end
  end
end
