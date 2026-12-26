defmodule RDF.XMLTest do
  use ExUnit.Case

  doctest RDF.XML

  import RDF.Sigils

  alias RDF.{Dataset, Graph, Serialization}

  alias RDF.Serialization.{
    EncodeError,
    InvalidEncodingError,
    NamedGraphsUnsupportedError,
    ParseError,
    RDFStarUnsupportedError
  }

  @triple {~I<http://example.com/S>, ~I<http://example.com/p>, ~L"Foo"}
  @graph Graph.new(@triple, prefixes: [ex: "http://example.com/"])

  # the decoder keeps the prefixes of the document, to which the encoder adds the rdf prefix
  @graph_with_rdf_prefix Graph.add_prefixes(@graph, rdf: RDF.NS.RDF)

  @xml ~S[<?xml version="1.0" encoding="utf-8"?>] <>
         ~S[<rdf:RDF xmlns:ex="http://example.com/" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">] <>
         ~S[<rdf:Description rdf:about="http://example.com/S"><ex:p>Foo</ex:p></rdf:Description>] <>
         ~S[</rdf:RDF>]

  @streamed_xml ~s[<?xml version="1.0" encoding="utf-8"?>\n] <>
                  ~s[<rdf:RDF xmlns:ex="http://example.com/" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">\n] <>
                  ~s[<rdf:Description rdf:about="http://example.com/S"><ex:p>Foo</ex:p></rdf:Description>\n] <>
                  ~S[</rdf:RDF>]

  # a property which can't be split into a namespace and the name of an XML element
  @unwritable_graph Graph.add(
                      @graph,
                      {~I<http://example.com/S>, ~I<http://example.com/123>, ~L"Foo"}
                    )
  @encode_error %EncodeError{
    format: RDF.XML,
    description:
      "property http://example.com/123 can't be written in RDF/XML, " <>
        "since it can't be split into a namespace and an XML name"
  }

  # a property which RDF/XML reserves as a term of its syntax
  @syntax_term_graph Graph.add(
                       @graph,
                       {~I<http://example.com/S>,
                        ~I<http://www.w3.org/1999/02/22-rdf-syntax-ns#li>, ~L"Foo"}
                     )
  @syntax_term_error %EncodeError{
    format: RDF.XML,
    description:
      "property http://www.w3.org/1999/02/22-rdf-syntax-ns#li can't be written in RDF/XML, " <>
        "which reserves it as a term of its syntax"
  }

  @unwritable_graphs [
    {@unwritable_graph, @encode_error},
    {@syntax_term_graph, @syntax_term_error}
  ]

  describe "format declaration" do
    test "metadata" do
      assert RDF.XML.name() == :rdf_xml
      assert RDF.XML.name_aliases() == ["rdfxml", "rdf/xml", "xml"]
      assert RDF.XML.label() == "RDF/XML"
      assert RDF.XML.iri() == ~I<http://www.w3.org/ns/formats/RDF_XML>
      assert RDF.XML.media_types() == ["application/rdf+xml"]
      assert RDF.XML.media_type() == "application/rdf+xml"
      assert RDF.XML.extensions() == ["rdf", "owl"]
      assert RDF.XML.extension() == "rdf"
      assert RDF.XML.structure_type() == :graph
      assert RDF.XML.rdf_star_support?() == false
    end

    test "capabilities" do
      assert RDF.XML.read_support?()
      assert RDF.XML.write_support?()
      assert RDF.XML.read_stream_support?()
      assert RDF.XML.write_stream_support?()

      assert RDF.XML.Decoder.streaming() == :preferred
      assert RDF.XML.Encoder.streaming() == :preferred
    end

    test "lookups on RDF.Serialization" do
      for name <- [:rdf_xml, "rdf_xml", "rdfxml", "xml", "RDF/XML"] do
        assert Serialization.format(name) == RDF.XML
      end

      assert Serialization.format_by_iri(~I<http://www.w3.org/ns/formats/RDF_XML>) == RDF.XML
      assert Serialization.format_by_media_type("application/rdf+xml; charset=utf-8") == RDF.XML
      assert Serialization.format_by_extension("rdf") == RDF.XML
      assert Serialization.format_by_extension(".owl") == RDF.XML

      # claimed by other formats or not named by any specification
      assert Serialization.format_by_extension("xml") == nil
      assert Serialization.format_by_media_type("application/xml") == nil
      assert Serialization.format_by_media_type("text/rdf+xml") == nil
    end
  end

  describe "options" do
    test "all options of the decoder are accepted" do
      for base <- [
            "http://example.com/",
            ~I<http://example.com/>,
            URI.parse("http://example.com/")
          ] do
        assert RDF.XML.read_string(@xml, base: base) ==
                 {:ok, Graph.set_base_iri(@graph_with_rdf_prefix, "http://example.com/")}
      end

      assert RDF.XML.read_string(@xml, base: nil, bnode_prefix: nil) ==
               {:ok, @graph_with_rdf_prefix}

      assert RDF.XML.read_string(@xml, base_iri: nil, bnode_prefix: "x") ==
               {:ok, @graph_with_rdf_prefix}
    end

    test "all options of the encoder are accepted" do
      assert RDF.XML.write_string(@graph,
               base: nil,
               base_iri: nil,
               prefixes: nil,
               implicit_base: false,
               use_rdf_id: nil,
               xml_declaration: true,
               producer: nil
             ) == {:ok, @xml}

      assert @graph |> RDF.XML.write_stream(use_rdf_id: nil, producer: nil) |> Enum.join() ==
               @streamed_xml

      assert RDF.XML.write_string(@graph,
               use_rdf_id: fn _ -> false end,
               xml_declaration: [version: "1.0", encoding: "utf-8"],
               producer: &Graph.descriptions/1
             ) == {:ok, @xml}
    end

    test "an unknown option is an error" do
      assert_raise NimbleOptions.ValidationError, ~r/unknown options \[:bnode_prefx\]/, fn ->
        RDF.XML.read_string(@xml, bnode_prefx: "x")
      end

      assert_raise NimbleOptions.ValidationError, ~r/unknown options \[:prefix\]/, fn ->
        RDF.XML.write_string(@graph, prefix: [ex: "http://example.com/"])
      end
    end

    test "an unknown option is ignored by the generic functions" do
      assert Serialization.read_string(@xml, format: :rdf_xml, indent: 2) ==
               {:ok, @graph_with_rdf_prefix}

      assert Serialization.write_string(@graph, format: :rdf_xml, indent: 2) == {:ok, @xml}
    end

    test "an invalid value is an error" do
      for opts <- [[bnode_prefix: 1], [base: 1]] do
        assert_raise NimbleOptions.ValidationError, fn -> RDF.XML.read_string(@xml, opts) end

        assert_raise NimbleOptions.ValidationError, fn ->
          Serialization.read_string(@xml, [format: :rdf_xml] ++ opts)
        end
      end

      for opts <- [[use_rdf_id: "yes"], [xml_declaration: "1.0"], [producer: []], [base: 1]] do
        assert_raise NimbleOptions.ValidationError, fn -> RDF.XML.write_string(@graph, opts) end

        assert_raise NimbleOptions.ValidationError, fn ->
          Serialization.write_string(@graph, [format: :rdf_xml] ++ opts)
        end
      end
    end
  end

  describe "data of the write functions" do
    test "descriptions, lists and streams of statements" do
      opts = [prefixes: [ex: "http://example.com/"]]

      for data <- [
            Graph.description(@graph, ~I<http://example.com/S>),
            [@triple],
            Stream.map([@triple], & &1)
          ] do
        assert RDF.XML.write_string(data, opts) == {:ok, @xml}
        assert data |> RDF.XML.write_stream(opts) |> Enum.join() == @streamed_xml
      end
    end

    test "datasets" do
      assert @graph |> Dataset.new() |> RDF.XML.write_string() == {:ok, @xml}

      dataset = @graph |> Graph.change_name(~I<http://example.com/Graph>) |> Dataset.new()

      assert RDF.XML.write_string(dataset) ==
               {:error, %NamedGraphsUnsupportedError{format: RDF.XML}}

      assert RDF.XML.write_string(dataset, on_named_graphs: :merge) == {:ok, @xml}
    end

    test "quoted triples" do
      graph = Graph.add(@graph, {@triple, ~I<http://example.com/p>, ~L"Bar"})

      assert RDF.XML.write_string(graph) == {:error, %RDFStarUnsupportedError{format: RDF.XML}}
      assert graph |> Graph.without_star_statements() |> RDF.XML.write_string() == {:ok, @xml}
    end

    test "the producer gets the graph the data is converted to" do
      test_pid = self()

      producer = fn data ->
        send(test_pid, {:producer_input, data})
        Graph.descriptions(data)
      end

      assert RDF.XML.write_string([@triple],
               prefixes: [ex: "http://example.com/"],
               producer: producer
             ) == {:ok, @xml}

      assert_received {:producer_input, %Graph{} = graph}
      assert graph == Graph.new(@triple)
    end
  end

  describe "files" do
    @describetag :tmp_dir

    test "reading", %{tmp_dir: tmp_dir} do
      path = Path.join(tmp_dir, "example.owl")
      File.write!(path, @streamed_xml)

      for opts <- [[], [stream: true], [stream: false]] do
        assert RDF.XML.read_file(path, opts) == {:ok, @graph_with_rdf_prefix}
        assert RDF.XML.read_file!(path, opts) == @graph_with_rdf_prefix
        assert RDF.read_file(path, opts) == {:ok, @graph_with_rdf_prefix}
      end
    end

    test "writing", %{tmp_dir: tmp_dir} do
      for {opts, expected, index} <- [
            {[], @streamed_xml, 1},
            {[stream: false], @xml, 2},
            {[stream: true], @streamed_xml, 3},
            {[stream: :string], @streamed_xml, 4}
          ] do
        path = Path.join(tmp_dir, "example-#{index}.rdf")

        assert RDF.XML.write_file(@graph, path, opts) == :ok
        assert File.read!(path) == expected

        assert RDF.XML.write_file!(@graph, path, [force: true] ++ opts) == :ok
        assert File.read!(path) == expected
      end
    end

    test "failures on reading are returned as exceptions", %{tmp_dir: tmp_dir} do
      missing = Path.join(tmp_dir, "missing.rdf")
      latin1 = Path.join(tmp_dir, "latin1.rdf")
      malformed = Path.join(tmp_dir, "malformed.rdf")
      File.write!(latin1, String.replace(@xml, "Foo", <<0xE9>>))
      File.write!(malformed, "<rdf:RDF")

      # documents which end before the root element, e.g. after an aborted download
      truncated =
        for {xml, index} <- Enum.with_index(["<!-- c", "<?p x", "<!DOCTYPE a> <?p x"]) do
          path = Path.join(tmp_dir, "truncated-#{index}.rdf")
          File.write!(path, xml)
          path
        end

      for opts <- [[], [stream: true], [stream: false]] do
        assert {:error, %File.Error{reason: :enoent}} = RDF.XML.read_file(missing, opts)
        assert RDF.XML.read_file(latin1, opts) == {:error, %InvalidEncodingError{format: RDF.XML}}

        assert RDF.XML.read_file(malformed, opts) ==
                 {:error,
                  %ParseError{
                    format: RDF.XML,
                    line: 1,
                    description: "unexpected end of input, expected token: :name_start_char"
                  }}

        assert RDF.XML.read_file(malformed, [base: "http://a#b#c"] ++ opts) ==
                 {:error,
                  %ParseError{format: RDF.XML, description: "invalid base URI: http://a#b#c"}}

        for path <- truncated do
          assert RDF.XML.read_file(path, opts) ==
                   {:error,
                    %ParseError{
                      format: RDF.XML,
                      description:
                        "unexpected end of input or invalid UTF-8 in a comment or processing " <>
                          "instruction before the root element"
                    }}
        end
      end
    end

    test "an encoder error on writing is returned before the file is touched", %{tmp_dir: tmp_dir} do
      new = Path.join(tmp_dir, "new.rdf")
      existing = Path.join(tmp_dir, "existing.rdf")
      File.write!(existing, @xml)

      for {graph, error} <- @unwritable_graphs,
          opts <- [[], [stream: true], [stream: false]],
          path <- [new, existing] do
        opts = [force: true] ++ opts

        assert RDF.XML.write_file(graph, path, opts) == {:error, error}
        assert RDF.write_file(graph, path, opts) == {:error, error}

        assert_raise EncodeError, Exception.message(error), fn ->
          RDF.XML.write_file!(graph, path, opts)
        end
      end

      refute File.exists?(new)
      assert File.read!(existing) == @xml
    end

    test "an encoder error in the middle of a lazy stream is returned as an exception",
         %{tmp_dir: tmp_dir} do
      path = Path.join(tmp_dir, "example.rdf")
      producer = &Stream.map(Graph.descriptions(&1), fn description -> description end)

      for {graph, error} <- @unwritable_graphs do
        assert RDF.XML.write_file(graph, path, force: true, producer: producer) ==
                 {:error, error}
      end
    end
  end
end
