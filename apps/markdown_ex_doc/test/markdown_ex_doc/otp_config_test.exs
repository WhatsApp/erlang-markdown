defmodule MarkdownExDoc.OTPConfigTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  setup do
    tmp = Path.join(System.tmp_dir!(), "otp_config_#{System.unique_integer([:positive])}")
    ebin = Path.join(tmp, "ebin")
    chunks = Path.join(tmp, "doc/chunks")
    File.mkdir_p!(ebin)
    File.mkdir_p!(chunks)
    module = :"otp_config_#{System.unique_integer([:positive])}"
    source = Path.join(tmp, "#{module}.erl")

    File.write!(source, """
    -module(#{module}).
    -moduledoc "A compiler Docs chunk.".
    -export([hello/0]).
    -doc "Hello from OTP.".
    -spec hello() -> ok.
    hello() -> ok.
    """)

    assert {:ok, ^module} =
             :compile.file(String.to_charlist(source), [
               :debug_info,
               {:outdir, String.to_charlist(ebin)}
             ])

    assert {:ok, {^module, [{~c"Docs", docs}]}} =
             :beam_lib.chunks(String.to_charlist(Path.join(ebin, "#{module}.beam")), [~c"Docs"])

    File.write!(Path.join(chunks, "#{module}.chunk"), docs)

    File.write!(
      Path.join(ebin, "#{module}.app"),
      "{application, #{module}, [{vsn, \"1.0\"}, {modules, [#{module}]}]}.\n"
    )

    on_exit(fn ->
      :code.purge(module)
      :code.delete(module)
      Code.delete_path(ebin)
      File.rm_rf!(tmp)
    end)

    %{tmp: tmp, ebin: ebin, module: module}
  end

  test "retains OTP tool modules for cross-application links", context do
    guide = Path.join(context.tmp, "guide.md")
    config = Path.join(context.tmp, "docs.exs")
    output = Path.join(context.tmp, "rendered")
    File.write!(guide, "# Guide\n\nUse `m:xref` to inspect calls.\n")

    File.write!(config, """
    [proglang: :erlang, extras: [#{inspect(guide)}], deps: [tools: "../tools"]]
    """)

    capture_io(fn ->
      MarkdownExDoc.CLI.main([
        "otp-config",
        "1.0",
        context.ebin,
        "--quiet",
        "-f",
        "html",
        "-c",
        config,
        "-o",
        output
      ])
    end)

    page = File.read!(Path.join(output, "guide.html"))
    assert page =~ ~s(<a href="../tools/xref.html"><code class="inline">xref</code></a>)
    refute page =~ "m:xref"
  end

  test "accepts OTP source_url_pattern functions from docs.exs", context do
    config = Path.join(context.tmp, "docs.exs")
    output = Path.join(context.tmp, "rendered")

    File.write!(config, """
    [
      proglang: :erlang,
      source_url_pattern: fn path, line ->
        "https://example.test/source/" <> Path.basename(path) <> "#L" <> Integer.to_string(line)
      end
    ]
    """)

    capture_io(fn ->
      MarkdownExDoc.CLI.main([
        "otp-config",
        "1.0",
        context.ebin,
        "--quiet",
        "-f",
        "html",
        "-c",
        config,
        "-o",
        output
      ])
    end)

    page = File.read!(Path.join(output, "#{context.module}.html"))
    assert page =~ "Hello from OTP."
    assert page =~ "https://example.test/source/#{context.module}.erl#L1"
    assert page =~ "https://example.test/source/#{context.module}.erl#L6"
  end

  test "renders OTP groups, annotations, assets, search and Markdown output", context do
    guide = Path.join(context.tmp, "guide.md")
    assets = Path.join(context.tmp, "assets")
    logo = Path.join(context.tmp, "logo.svg")
    config = Path.join(context.tmp, "docs.exs")
    output = Path.join(context.tmp, "rendered")
    source = "# Guide\n\nGuide body. \n"
    File.mkdir_p!(assets)
    File.write!(Path.join(assets, "example.txt"), "asset bytes\n")
    File.write!(logo, "<svg xmlns=\"http://www.w3.org/2000/svg\"></svg>")
    File.write!(guide, source)

    File.write!(config, """
    [
      proglang: :erlang,
      extras: [#{inspect(guide)}],
      groups_for_docs: [Entry: fn md -> md[:name] == :hello end],
      annotations_for_docs: fn _ -> ["OTP annotation"] end,
      groups_for_extras: [Guides: ~r/guide\\.md$/],
      search: [%{name: "OTP search", help: "Search OTP docs"}],
      assets: %{#{inspect(assets)} => "assets"},
      logo: #{inspect(logo)},
      warnings_as_errors: true
    ]
    """)

    capture_io(fn ->
      MarkdownExDoc.CLI.main([
        "otp-config",
        "1.0",
        context.ebin,
        "--quiet",
        "-f",
        "html",
        "-f",
        "markdown",
        "--homepage-url",
        "../../index.html",
        "-c",
        config,
        "-o",
        output
      ])
    end)

    page = File.read!(Path.join(output, "#{context.module}.html"))
    assert page =~ ~s(href="../../index.html" class="sidebar-projectName")
    assert page =~ "OTP annotation"
    assert page =~ ~s(id="entry")
    assert page =~ "OTP search"
    assert page =~ "Search OTP docs"
    assert page =~ ~s(src="assets/logo.svg")
    assert File.read!(Path.join(output, "assets/logo.svg")) == File.read!(logo)
    assert File.read!(Path.join(output, "assets/example.txt")) == "asset bytes\n"
    assert File.read!(Path.join(output, "guide.md")) == source
    assert File.read!(Path.join(output, "#{context.module}.md")) =~ "Hello from OTP."
    assert File.read!(Path.join(output, "llms.txt")) =~ "Guides"

    assert File.read!(Path.join(output, ".build.markdown")) ==
             Enum.map_join(
               Enum.sort(["api-reference.md", "guide.md", "llms.txt", "#{context.module}.md"]),
               &"#{&1}\n"
             )

    [sidebar] = Path.wildcard(Path.join(output, "dist/sidebar_items-*.js"))
    assert File.read!(sidebar) =~ ~s("group":"Guides")
  end

  test "supports --version without project arguments" do
    assert capture_io(fn -> MarkdownExDoc.CLI.main(["--version"]) end) == "ExDoc v0.40.4\n"
  end

  test "warnings-as-errors fails after rendering and honors the configured skip list", context do
    guide = Path.join(context.tmp, "missing.md")
    config = Path.join(context.tmp, "docs.exs")
    File.write!(guide, "# Missing\n\n`m:md7_missing_reference`\n")

    for skip <- [false, true] do
      output = Path.join(context.tmp, "rendered-#{skip}")
      skips = if skip, do: ["missing.md"], else: []

      File.write!(config, """
      [proglang: :erlang, extras: [#{inspect(guide)}],
       skip_undefined_reference_warnings_on: #{inspect(skips)}]
      """)

      stderr =
        capture_io(:stderr, fn ->
          File.cd!(context.tmp, fn ->
            run = fn ->
              MarkdownExDoc.CLI.main([
                "otp-config",
                "1.0",
                context.ebin,
                "--quiet",
                "-f",
                "html",
                "--warnings-as-errors",
                "-c",
                config,
                "-o",
                output
              ])
            end

            if skip, do: run.(), else: assert(catch_exit(run.()) == {:shutdown, 1})
          end)
        end)

      assert File.exists?(Path.join(output, "missing.html"))

      if skip do
        assert stderr == ""
      else
        assert stderr =~ "md7_missing_reference"
        assert stderr =~ "failed due to warnings while using the --warnings-as-errors option"
      end
    end
  end
end
