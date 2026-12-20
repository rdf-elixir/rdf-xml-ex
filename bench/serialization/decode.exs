Code.require_file(Path.expand("../support/setup.exs", __DIR__))

alias RDF.Bench
alias RDF.Bench.Generators

# A file stream hands a document over line by line, so the layout decides about the size of
# the chunks the decoder gets:
#
# - `:single_line` - the whole document in one line, as the encoder writes a string
# - `:descriptions` - one description per line, as the encoder writes a stream
# - `:elements` - one property element per line, as most other tools write their documents
documents =
  Enum.map(Bench.sizes(), fn size ->
    graph = Generators.graph(size)
    single_line = RDF.XML.write_string!(graph)

    {Bench.input_name(size),
     %{
       single_line: single_line,
       descriptions: graph |> RDF.XML.write_stream() |> Enum.join(),
       elements: String.replace(single_line, "><", ">\n<")
     }}
  end)

Bench.run(
  "serialization/decode/read_string",
  %{"RDF/XML" => fn %{elements: string} -> RDF.XML.read_string!(string) end},
  inputs: documents
)

# The `stream:` values are given explicitly, so that the suite measures the same on both
# sides of a change of the streaming declaration of the decoder.
Bench.with_tmp_dir(fn dir ->
  files =
    Enum.map(documents, fn {input_name, encoded} ->
      paths =
        Map.new(encoded, fn {layout, string} ->
          path = Path.join(dir, "#{layout}-#{String.replace(input_name, " ", "_")}")
          File.write!(path, string)
          {layout, path}
        end)

      {input_name, paths}
    end)

  Bench.run(
    "serialization/decode/read_file",
    for layout <- [:single_line, :descriptions, :elements], stream <- [false, true], into: %{} do
      {"#{layout} (stream: #{stream})",
       fn files -> RDF.XML.read_file!(files[layout], stream: stream) end}
    end,
    inputs: files
  )
end)
