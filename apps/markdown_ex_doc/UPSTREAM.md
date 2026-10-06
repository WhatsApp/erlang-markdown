# Upstream ExDoc

This fork incorporates the applicable changes through ExDoc v0.40.4:

- Repository: `https://github.com/elixir-lang/ex_doc`
- Release: `v0.40.4` (2026-09-03)
- Commit: `80270f3a4c4fe0d85c4b86029128e50995fcc21a`
- Previous snapshot: `281d449e820e8b46aa30c18a91ad49073599fb97`

The 22-commit update includes package-subdomain HexDocs links, navigation across
documentation builds, `api_reference_noindex`, reproducible Makeup group IDs,
stable EPUB identifiers and `SOURCE_DATE_EPOCH` metadata, and the Remix Design
Apache-2.0 font notices. Frontend bundles are rebuilt from the updated sources.
The self-doc parity repairs additionally port application-level shell lexer
registration, natural entry sorting, opaque/optional-callback metadata, the
HTML extra-page template and EPUB's `samp` highlight tags. The local adapter
matches the reference's inline-code whitespace, list padding and table alignment.

The fork keeps its `Markdown.ExDoc.*` namespace, its own application version,
Erlang retriever, and local `markdown` adapter. It does not implement upstream's
Elixir language retriever or `mix docs` task, so the release's Elixir typespec
line-metadata fix and Mix dependency-URL inference have no corresponding code
here. The EarmarkParser dependency bump does not apply: this application uses
the sibling Erlang parser. These remain explicit fork boundaries, not claims of
complete ExDoc feature parity; see [PARITY.md](PARITY.md).

Existing Hex/npm toolchain upgrades are retained where newer than this release's
lockfile. In particular, the frontend uses ESLint 10 with Standard's attributed
rule list, rather than upstream's older lint configuration.
The added HTML and C lexer packages use their latest releases, 1.0.0 and 0.1.1.
An ExDoc-only token adapter maps HTML text, quoted attributes, comments and
entities to the reference formatting without changing their bytes or the
registered lexer. The Markdown adapter also handles Earmark's multiword fences,
unbalanced brackets inside links, and padded/marker-only list behavior. Forty
exact reference fixtures cover these cases. Native parser behavior is unchanged.

Full self-doc output parity remains required: complete file/EPUB comparisons
still report producer, attribute, manifest, index and asset differences. Elixir
retriever support and the OTP-source/top-100 Hex comparisons remain required
work; the fork boundaries above do not waive them.

The reference comparison uses the release's `ex_doc_otp_29` escript, SHA-256
`a7380157280beba3e8772edc9070f114681a807ab51cea5143516afff5ef12c8`, verified
against the GitHub release metadata.
