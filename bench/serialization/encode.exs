Code.require_file(Path.expand("../support/setup.exs", __DIR__))

alias RDF.Bench
alias RDF.Bench.Generators

data = Enum.map(Bench.sizes(), &{Bench.input_name(&1), Generators.graph(&1)})

Bench.run(
  "serialization/encode/write_string",
  %{"RDF/XML" => fn graph -> RDF.XML.write_string!(graph) end},
  inputs: data
)

# The `stream:` values are given explicitly, so that the suite measures the same on both
# sides of a change of the streaming declaration of the encoder.
# `force: true` is required because the default file mode is [:write, :exclusive]
# and every iteration writes to the same path.
Bench.with_tmp_dir(fn dir ->
  file = &Path.join(dir, &1)

  Bench.run(
    "serialization/encode/write_file",
    %{
      "RDF/XML (stream: false)" => fn graph ->
        RDF.XML.write_file!(graph, file.("plain"), stream: false, force: true)
      end,
      "RDF/XML (stream: :iodata)" => fn graph ->
        RDF.XML.write_file!(graph, file.("iodata"), stream: :iodata, force: true)
      end,
      "RDF/XML (stream: :string)" => fn graph ->
        RDF.XML.write_file!(graph, file.("string"), stream: :string, force: true)
      end
    },
    inputs: data
  )
end)

# The encoder-level stream, isolated from the file system.
Bench.run(
  "serialization/encode/write_stream",
  %{
    "RDF/XML (mode: :string)" => fn graph ->
      graph |> RDF.XML.write_stream(mode: :string) |> Stream.run()
    end,
    "RDF/XML (mode: :iodata)" => fn graph ->
      graph |> RDF.XML.write_stream(mode: :iodata) |> Stream.run()
    end
  },
  inputs: data
)
