defmodule RDF.XML.EncoderTest do
  use ExUnit.Case, async: false

  use RDF.Vocabulary.Namespace
  defvocab EX, base_iri: "http://example.com/", terms: [], strict: false

  doctest RDF.XML.Encoder

  alias RDF.XML.{Decoder, Encoder}
  alias RDF.{Graph, IRI, XSD, Turtle}
  alias RDF.Serialization.EncodeError

  import RDF.Sigils

  @example_graph """
                 @prefix eric:    <http://www.w3.org/People/EM/contact#> .
                 @prefix contact: <http://www.w3.org/2000/10/swap/pim/contact#> .
                 @prefix rdf:     <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .
                 @prefix rdfs:    <http://www.w3.org/2000/01/rdf-schema#> .

                 eric:me
                   rdf:type contact:Person ;
                   contact:fullName "Eric Miller" ;
                   contact:mailbox <mailto:e.miller123(at)example> ;
                   contact:personalTitle "Dr."
                 .

                 <http://example.com/Foo>
                   rdf:type <http://example.com/Bar>, <http://example.com/Baz> ;
                   rdfs:comment "Comment", "Kommentar"@de
                 .
                 """
                 |> Turtle.read_string!()

  test "full example" do
    assert (result = Encoder.encode!(@example_graph)) ==
             ~S[<?xml version="1.0" encoding="utf-8"?>] <>
               ~S[<rdf:RDF ] <>
               ~S[xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" ] <>
               ~S[xmlns:eric="http://www.w3.org/People/EM/contact#" ] <>
               ~S[xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" ] <>
               ~S[xmlns:rdfs="http://www.w3.org/2000/01/rdf-schema#">] <>
               ~S[<rdf:Description rdf:about="http://example.com/Foo">] <>
               ~S[<rdf:type rdf:resource="http://example.com/Bar"/>] <>
               ~S[<rdf:type rdf:resource="http://example.com/Baz"/>] <>
               ~S[<rdfs:comment xml:lang="de">Kommentar</rdfs:comment>] <>
               ~S[<rdfs:comment>Comment</rdfs:comment>] <>
               ~S[</rdf:Description>] <>
               ~S[<contact:Person rdf:about="http://www.w3.org/People/EM/contact#me">] <>
               ~S[<contact:fullName>Eric Miller</contact:fullName>] <>
               ~S[<contact:mailbox rdf:resource="mailto:e.miller123(at)example"/>] <>
               ~S[<contact:personalTitle>Dr.</contact:personalTitle>] <>
               ~S[</contact:Person>] <>
               ~S[</rdf:RDF>]

    assert RDF.XML.Decoder.decode(result) == {:ok, @example_graph}
  end

  test "with xml_declaration: false option" do
    assert (result = Encoder.encode!(@example_graph, xml_declaration: false)) ==
             ~S[<rdf:RDF ] <>
               ~S[xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" ] <>
               ~S[xmlns:eric="http://www.w3.org/People/EM/contact#" ] <>
               ~S[xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" ] <>
               ~S[xmlns:rdfs="http://www.w3.org/2000/01/rdf-schema#">] <>
               ~S[<rdf:Description rdf:about="http://example.com/Foo">] <>
               ~S[<rdf:type rdf:resource="http://example.com/Bar"/>] <>
               ~S[<rdf:type rdf:resource="http://example.com/Baz"/>] <>
               ~S[<rdfs:comment xml:lang="de">Kommentar</rdfs:comment>] <>
               ~S[<rdfs:comment>Comment</rdfs:comment>] <>
               ~S[</rdf:Description>] <>
               ~S[<contact:Person rdf:about="http://www.w3.org/People/EM/contact#me">] <>
               ~S[<contact:fullName>Eric Miller</contact:fullName>] <>
               ~S[<contact:mailbox rdf:resource="mailto:e.miller123(at)example"/>] <>
               ~S[<contact:personalTitle>Dr.</contact:personalTitle>] <>
               ~S[</contact:Person>] <>
               ~S[</rdf:RDF>]

    assert RDF.XML.Decoder.decode(result) == {:ok, @example_graph}
  end

  test "with custom producer function" do
    producer_fun = fn graph ->
      {first, rest} = Graph.pop(graph, ~I<http://www.w3.org/People/EM/contact#me>)
      Stream.concat([first], Graph.descriptions(rest))
    end

    assert (result = Encoder.encode!(@example_graph, producer: producer_fun)) ==
             ~S[<?xml version="1.0" encoding="utf-8"?>] <>
               ~S[<rdf:RDF ] <>
               ~S[xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" ] <>
               ~S[xmlns:eric="http://www.w3.org/People/EM/contact#" ] <>
               ~S[xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" ] <>
               ~S[xmlns:rdfs="http://www.w3.org/2000/01/rdf-schema#">] <>
               ~S[<contact:Person rdf:about="http://www.w3.org/People/EM/contact#me">] <>
               ~S[<contact:fullName>Eric Miller</contact:fullName>] <>
               ~S[<contact:mailbox rdf:resource="mailto:e.miller123(at)example"/>] <>
               ~S[<contact:personalTitle>Dr.</contact:personalTitle>] <>
               ~S[</contact:Person>] <>
               ~S[<rdf:Description rdf:about="http://example.com/Foo">] <>
               ~S[<rdf:type rdf:resource="http://example.com/Bar"/>] <>
               ~S[<rdf:type rdf:resource="http://example.com/Baz"/>] <>
               ~S[<rdfs:comment xml:lang="de">Kommentar</rdfs:comment>] <>
               ~S[<rdfs:comment>Comment</rdfs:comment>] <>
               ~S[</rdf:Description>] <>
               ~S[</rdf:RDF>]

    assert RDF.XML.Decoder.decode(result) == {:ok, @example_graph}

    expected_stream_result =
      ~s[<?xml version="1.0" encoding="utf-8"?>\n] <>
        ~S[<rdf:RDF ] <>
        ~S[xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" ] <>
        ~S[xmlns:eric="http://www.w3.org/People/EM/contact#" ] <>
        ~S[xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" ] <>
        ~s[xmlns:rdfs="http://www.w3.org/2000/01/rdf-schema#">\n] <>
        ~S[<contact:Person rdf:about="http://www.w3.org/People/EM/contact#me">] <>
        ~S[<contact:fullName>Eric Miller</contact:fullName>] <>
        ~S[<contact:mailbox rdf:resource="mailto:e.miller123(at)example"/>] <>
        ~S[<contact:personalTitle>Dr.</contact:personalTitle>] <>
        ~s[</contact:Person>\n] <>
        ~S[<rdf:Description rdf:about="http://example.com/Foo">] <>
        ~S[<rdf:type rdf:resource="http://example.com/Bar"/>] <>
        ~S[<rdf:type rdf:resource="http://example.com/Baz"/>] <>
        ~S[<rdfs:comment xml:lang="de">Kommentar</rdfs:comment>] <>
        ~S[<rdfs:comment>Comment</rdfs:comment>] <>
        ~s[</rdf:Description>\n] <>
        ~S[</rdf:RDF>]

    assert Encoder.stream(@example_graph, producer: producer_fun, mode: :string)
           |> Enum.join() ==
             expected_stream_result

    assert Encoder.stream(@example_graph, producer: producer_fun, mode: :iodata)
           |> Enum.to_list()
           |> IO.iodata_to_binary() ==
             expected_stream_result
  end

  test "resource URI" do
    assert Graph.new({EX.S, EX.p(), EX.O}, prefixes: [ex: EX])
           |> Encoder.encode!() ==
             xml_description(~s[<ex:p rdf:resource="#{IRI.to_string(EX.O)}"/>])
  end

  test "resource URI against base" do
    assert Graph.new({EX.S, EX.p(), EX.O}, prefixes: [ex: EX])
           |> Encoder.encode!(base_iri: EX) ==
             xml_description_with_base(~S[<ex:p rdf:resource="O"/>])

    assert Graph.new({EX.S, EX.p(), EX.O}, prefixes: [ex: EX], base_iri: EX)
           |> Encoder.encode!() ==
             xml_description_with_base(~S[<ex:p rdf:resource="O"/>])
  end

  test "resource URI against base with use_rdf_id: true" do
    assert Graph.new({EX.__base_iri__() <> "#S", EX.p(), RDF.iri(EX.__base_iri__() <> "#O")},
             prefixes: [ex: EX],
             base_iri: EX
           )
           |> Encoder.encode!(use_rdf_id: true) ==
             xml_description_with_base(~S[<ex:p rdf:resource="#O"/>],
               subject: ~S[rdf:ID="S"]
             )
  end

  test "resource URI against base with a use_rdf_id function" do
    assert Graph.new(
             [
               {EX.__base_iri__() <> "#S1", EX.p(), RDF.iri(EX.__base_iri__() <> "#O1")},
               {EX.__base_iri__() <> "#S2",
                %{
                  RDF.type() => EX.UseRdfId,
                  EX.p() => RDF.iri(EX.__base_iri__() <> "#O2")
                }}
             ],
             prefixes: [ex: EX],
             base_iri: EX
           )
           |> Encoder.encode!(
             use_rdf_id: fn description ->
               RDF.iri(EX.UseRdfId) in RDF.Description.get(description, RDF.type(), [])
             end
           ) ==
             ~S[<?xml version="1.0" encoding="utf-8"?>] <>
               ~s[<rdf:RDF xml:base="#{EX.__base_iri__()}" xmlns:ex="http://example.com/" xmlns:rdf="#{RDF.__base_iri__()}">] <>
               ~s[<rdf:Description rdf:about="#S1">] <>
               ~s[<ex:p rdf:resource="#O1"/>] <>
               ~S[</rdf:Description>] <>
               ~s[<ex:UseRdfId rdf:ID="S2">] <>
               ~s[<ex:p rdf:resource="#O2"/>] <>
               ~S[</ex:UseRdfId>] <>
               ~S[</rdf:RDF>]
  end

  test "resource URI against base with implicit_base: true" do
    assert Graph.new({EX.S, EX.p(), EX.O}, prefixes: [ex: EX])
           |> Encoder.encode!(base_iri: EX, implicit_base: true) ==
             xml_description(~S[<ex:p rdf:resource="O"/>], subject: ~S[rdf:about="S"])

    assert Graph.new({EX.S, EX.p(), EX.O}, prefixes: [ex: EX], base_iri: EX)
           |> Encoder.encode!(implicit_base: true) ==
             xml_description(~S[<ex:p rdf:resource="O"/>], subject: ~S[rdf:about="S"])

    assert Graph.new({EX.__base_iri__() <> "#S", EX.p(), RDF.iri(EX.__base_iri__() <> "#O")},
             prefixes: [ex: EX],
             base_iri: EX
           )
           |> Encoder.encode!(use_rdf_id: true, implicit_base: true) ==
             xml_description(~S[<ex:p rdf:resource="#O"/>],
               subject: ~S[rdf:ID="S"]
             )
  end

  test "when base URI contains fragments (which are essentially ignored)" do
    assert Graph.new({EX.S, EX.p(), EX.O},
             prefixes: [ex: EX],
             base_iri: EX.__base_iri__() <> "#foo"
           )
           |> Encoder.encode!() ==
             xml_description_with_base(~S[<ex:p rdf:resource="O"/>])

    assert Graph.new({EX.__base_iri__() <> "#S", EX.p(), RDF.iri(EX.__base_iri__() <> "#O")},
             prefixes: [ex: EX],
             base_iri: EX.__base_iri__() <> "#foo"
           )
           |> Encoder.encode!(use_rdf_id: true) ==
             xml_description_with_base(~S[<ex:p rdf:resource="#O"/>],
               subject: ~S[rdf:ID="S"]
             )
  end

  test "string literal" do
    assert Graph.new({EX.S, EX.p(), ~L"Foo"}, prefixes: [ex: EX])
           |> Encoder.encode!() ==
             xml_description("<ex:p>Foo</ex:p>")
  end

  test "language-tagged literal" do
    assert Graph.new({EX.S, EX.p(), ~L"Foo"de}, prefixes: [ex: EX])
           |> Encoder.encode!() ==
             xml_description(~S[<ex:p xml:lang="de">Foo</ex:p>])
  end

  test "typed literal" do
    assert Graph.new({EX.S, EX.p(), XSD.integer(42)}, prefixes: [ex: EX])
           |> Encoder.encode!() ==
             xml_description(
               ~S[<ex:p rdf:datatype="http://www.w3.org/2001/XMLSchema#integer">42</ex:p>]
             )

    assert Graph.new({EX.S, EX.p(), XSD.integer(42)}, prefixes: [ex: EX])
           |> Encoder.encode!(base_iri: "http://example.com/foo") ==
             xml_description_with_base(
               ~S[<ex:p rdf:datatype="http://www.w3.org/2001/XMLSchema#integer">42</ex:p>],
               base: "http://example.com/foo",
               subject: ~S[rdf:about="http://example.com/S"]
             )
  end

  test "rdf:XMLLiteral" do
    assert Graph.new({EX.S, EX.p(), RDF.literal("<b>Foo</b>", datatype: RDF.XMLLiteral)},
             prefixes: [ex: EX]
           )
           |> Encoder.encode!() ==
             xml_description(~S[<ex:p rdf:parseType="Literal"><b>Foo</b></ex:p>])
  end

  test "empty xmlns" do
    assert Graph.new([{EX.S, EX.p(), EX.O}, {EX.S, RDF.type(), EX.Class}], prefixes: [nil: EX])
           |> Encoder.encode!() ==
             ~S[<?xml version="1.0" encoding="utf-8"?>] <>
               ~s[<rdf:RDF xmlns="#{EX.__base_iri__()}" xmlns:rdf="#{RDF.__base_iri__()}">] <>
               ~s[<Class rdf:about="#{IRI.to_string(EX.S)}">] <>
               ~s[<p rdf:resource="#{IRI.to_string(EX.O)}"/>] <>
               ~S[</Class>] <>
               ~S[</rdf:RDF>]
  end

  test "empty prefix as xmlns" do
    assert Graph.new([{EX.S, EX.p(), EX.O}, {EX.S, RDF.type(), EX.Class}], prefixes: ["": EX])
           |> Encoder.encode!() ==
             ~S[<?xml version="1.0" encoding="utf-8"?>] <>
               ~s[<rdf:RDF xmlns="#{EX.__base_iri__()}" xmlns:rdf="#{RDF.__base_iri__()}">] <>
               ~s[<Class rdf:about="#{IRI.to_string(EX.S)}">] <>
               ~s[<p rdf:resource="#{IRI.to_string(EX.O)}"/>] <>
               ~S[</Class>] <>
               ~S[</rdf:RDF>]
  end

  test "roundtrip of a document with a default namespace" do
    xml =
      ~S[<?xml version="1.0" encoding="utf-8"?>] <>
        ~S[<rdf:RDF xmlns="http://example.org/ont#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">] <>
        ~S[<SomeClass rdf:about="http://example.org/x">] <>
        ~S[<name>x</name>] <>
        ~S[</SomeClass>] <>
        ~S[</rdf:RDF>]

    assert xml |> RDF.XML.Decoder.decode!() |> Encoder.encode!() == xml
  end

  test "the rdf prefix is declared when it's missing in the prefixes" do
    graph = Graph.new([{EX.S, EX.p(), EX.O}], prefixes: [ex: EX])

    expected_result =
      ~S[<?xml version="1.0" encoding="utf-8"?>] <>
        ~S[<rdf:RDF xmlns:ex="http://example.com/" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">] <>
        ~S[<rdf:Description rdf:about="http://example.com/S">] <>
        ~S[<ex:p rdf:resource="http://example.com/O"/>] <>
        ~S[</rdf:Description>] <>
        ~S[</rdf:RDF>]

    assert Encoder.encode!(graph) == expected_result
    assert Encoder.encode!(graph, prefixes: [ex: EX]) == expected_result
    assert expected_result |> RDF.XML.Decoder.decode!() |> Graph.triples() == Graph.triples(graph)

    assert Encoder.stream(graph) |> Enum.join() ==
             ~s[<?xml version="1.0" encoding="utf-8"?>\n] <>
               ~s[<rdf:RDF xmlns:ex="http://example.com/" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">\n] <>
               ~S[<rdf:Description rdf:about="http://example.com/S">] <>
               ~S[<ex:p rdf:resource="http://example.com/O"/>] <>
               ~s[</rdf:Description>\n] <>
               ~S[</rdf:RDF>]
  end

  test "of several prefixes which fit an IRI the first in alphabetical order is used" do
    graph = Graph.new([{EX.S, RDF.type(), EX.Class}, {EX.S, EX.p(), EX.O}])

    description =
      ~S[<an_example:Class rdf:about="http://example.com/S">] <>
        ~S[<an_example:p rdf:resource="http://example.com/O"/></an_example:Class>]

    # in whatever order they are given
    for prefixes <- [[ex: EX, an_example: EX], [an_example: EX, ex: EX]] do
      assert (result = Encoder.encode!(graph, prefixes: prefixes)) ==
               ~S[<?xml version="1.0" encoding="utf-8"?>] <>
                 ~S[<rdf:RDF xmlns:an_example="http://example.com/" xmlns:ex="http://example.com/" ] <>
                 ~S[xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">] <>
                 description <> ~S[</rdf:RDF>]

      assert graph |> Encoder.stream(prefixes: prefixes) |> Enum.at(2) == description <> "\n"
      assert result |> Decoder.decode!() |> Graph.triples() == Graph.triples(graph)
    end
  end

  describe "properties without a fitting prefix" do
    @rdf_ns ~S[xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"]

    test "their namespaces are declared under generated prefixes" do
      graph =
        Graph.new([
          {EX.S, ~I<http://example.org/b#p>, ~L"1"},
          {EX.S, ~I<http://example.org/a/p>, EX.O},
          {EX.S2, ~I<http://example.org/a/q>, ~B"b"}
        ])

      declarations =
        @rdf_ns <> ~S[ xmlns:ns1="http://example.org/a/" xmlns:ns2="http://example.org/b#"]

      description1 =
        ~S[<rdf:Description rdf:about="http://example.com/S">] <>
          ~S[<ns1:p rdf:resource="http://example.com/O"/><ns2:p>1</ns2:p></rdf:Description>]

      description2 =
        ~S[<rdf:Description rdf:about="http://example.com/S2">] <>
          ~S[<ns1:q rdf:nodeID="b"/></rdf:Description>]

      assert (result = Encoder.encode!(graph, prefixes: [])) ==
               ~S[<?xml version="1.0" encoding="utf-8"?>] <>
                 "<rdf:RDF #{declarations}>" <> description1 <> description2 <> "</rdf:RDF>"

      assert graph |> Encoder.stream(prefixes: []) |> Enum.to_list() == [
               ~s[<?xml version="1.0" encoding="utf-8"?>\n],
               "<rdf:RDF #{declarations}>\n",
               description1 <> "\n",
               description2 <> "\n",
               "</rdf:RDF>"
             ]

      assert result |> Decoder.decode!() |> Graph.isomorphic?(graph)
    end

    test "given prefixes are kept and not shadowed" do
      graph =
        Graph.new(
          [
            {EX.S, EX.p(), ~L"1"},
            {EX.S, ~I<http://example.org/a#p>, ~L"2"},
            {EX.S, ~I<http://example.org/b#p>, ~L"3"}
          ],
          prefixes: [ns1: EX, ns3: "http://example.org/unused#"]
        )

      result =
        ~S[<?xml version="1.0" encoding="utf-8"?>] <>
          ~s[<rdf:RDF xmlns:ns1="http://example.com/" xmlns:ns3="http://example.org/unused#" #{@rdf_ns}] <>
          ~S[ xmlns:ns2="http://example.org/a#" xmlns:ns4="http://example.org/b#">] <>
          ~S[<rdf:Description rdf:about="http://example.com/S">] <>
          ~S[<ns1:p>1</ns1:p><ns2:p>2</ns2:p><ns4:p>3</ns4:p>] <>
          ~S[</rdf:Description></rdf:RDF>]

      assert Encoder.encode!(graph) == result
      assert result |> Decoder.decode!() |> Graph.triples() == Graph.triples(graph)
    end

    test "a given prefix is not used, when it doesn't leave an XML name" do
      for {iri, namespace, name} <- [
            {"http://example.com/123abc", "http://example.com/123", "abc"},
            {"http://example.com/a%20b", "http://example.com/a%20", "b"},
            {"http://example.com/a:b", "http://example.com/a:", "b"},
            {"http://example.com/a/b", "http://example.com/a/", "b"},
            {"http://example.com/?a=1&b", "http://example.com/?a=1&amp;", "b"}
          ] do
        graph = Graph.new({EX.S, RDF.iri(iri), ~L"Foo"}, prefixes: [ex: EX])

        assert (result = Encoder.encode!(graph)) ==
                 ~S[<?xml version="1.0" encoding="utf-8"?>] <>
                   ~s[<rdf:RDF xmlns:ex="http://example.com/" #{@rdf_ns} xmlns:ns1="#{namespace}">] <>
                   ~S[<rdf:Description rdf:about="http://example.com/S">] <>
                   "<ns1:#{name}>Foo</ns1:#{name}></rdf:Description></rdf:RDF>"

        assert result |> Decoder.decode!() |> Graph.triples() == Graph.triples(graph)
      end
    end

    test "another given prefix which leaves an XML name is used" do
      graph =
        Graph.new({EX.S, ~I<http://example.com/1a>, ~L"Foo"},
          prefixes: [a: EX, b: "http://example.com/1"]
        )

      assert Encoder.encode!(graph) ==
               ~S[<?xml version="1.0" encoding="utf-8"?>] <>
                 ~s[<rdf:RDF xmlns:a="http://example.com/" xmlns:b="http://example.com/1" #{@rdf_ns}>] <>
                 ~S[<rdf:Description rdf:about="http://example.com/S">] <>
                 ~S[<b:a>Foo</b:a></rdf:Description></rdf:RDF>]
    end

    test "a given prefix is not used, when the IRI repeats its namespace" do
      graph =
        Graph.new(
          [
            {EX.S, ~I<http://example.com/http://example.com/p>, ~L"Foo"},
            {EX.S, RDF.type(), ~I<http://example.com/http://example.com/T>}
          ],
          prefixes: [ex: EX]
        )

      assert (result = Encoder.encode!(graph)) ==
               ~S[<?xml version="1.0" encoding="utf-8"?>] <>
                 ~s[<rdf:RDF xmlns:ex="http://example.com/" #{@rdf_ns}] <>
                 ~S[ xmlns:ns1="http://example.com/http://example.com/">] <>
                 ~S[<rdf:Description rdf:about="http://example.com/S">] <>
                 ~S[<ns1:p>Foo</ns1:p>] <>
                 ~S[<rdf:type rdf:resource="http://example.com/http://example.com/T"/>] <>
                 ~S[</rdf:Description></rdf:RDF>]

      assert result |> Decoder.decode!() |> Graph.triples() == Graph.triples(graph)
    end

    test "names with non-ASCII characters" do
      graph = Graph.new({EX.S, ~I<http://example.com/größe>, ~L"Foo"}, prefixes: [ex: EX])

      assert (result = Encoder.encode!(graph)) == xml_description("<ex:größe>Foo</ex:größe>")
      assert result |> Decoder.decode!() |> Graph.triples() == Graph.triples(graph)
    end

    test "properties which can't be written" do
      for {property, description} <- [
            {~I<http://example.com/123>,
             "property http://example.com/123 can't be written in RDF/XML, " <>
               "since it can't be split into a namespace and an XML name"},
            {~I<http://example.com/>,
             "property http://example.com/ can't be written in RDF/XML, " <>
               "since it can't be split into a namespace and an XML name"},
            {~B"p", "blank node _:p can't be written as a property in RDF/XML"}
          ] do
        graph = Graph.new([{EX.S, EX.p(), EX.O}, {EX.S, property, EX.O}], prefixes: [ex: EX])
        error = %EncodeError{format: RDF.XML, description: description}

        assert Encoder.encode(graph) == {:error, error}

        # already by the call, not when the stream is consumed
        assert_raise EncodeError, Exception.message(error), fn -> Encoder.stream(graph) end
      end
    end

    test "properties which can't be written, but are not produced" do
      graph =
        Graph.new([{EX.S, EX.p(), ~L"Foo"}, {EX.S2, ~I<http://example.com/123>, ~L"Bar"}],
          prefixes: [ex: EX]
        )

      for producer <- [
            &[Graph.description(&1, EX.S)],
            &Stream.reject(Graph.descriptions(&1), fn d -> d.subject == RDF.iri(EX.S2) end)
          ] do
        assert Encoder.encode!(graph, producer: producer) ==
                 xml_description("<ex:p>Foo</ex:p>")

        assert graph |> Encoder.stream(producer: producer) |> Enum.at(2) ==
                 ~s[<rdf:Description rdf:about="http://example.com/S"><ex:p>Foo</ex:p></rdf:Description>\n]
      end
    end

    test "with a producer which returns a lazy stream" do
      graph =
        Graph.new([
          {EX.S, ~I<http://example.org/a#p>, EX.O},
          {EX.S, ~I<http://example.org/b#p>, XSD.integer(1)},
          {EX.S, EX.p(), ~L"Foo"}
        ])

      opts = [prefixes: [ex: EX], producer: &Stream.map(Graph.descriptions(&1), fn d -> d end)]

      assert Encoder.encode!(graph, opts) == Encoder.encode!(graph, prefixes: [ex: EX])

      # the prefixes are not known at the root element, so they are declared where they are used
      assert (result = graph |> Encoder.stream(opts) |> Enum.join()) ==
               ~s[<?xml version="1.0" encoding="utf-8"?>\n] <>
                 ~s[<rdf:RDF xmlns:ex="http://example.com/" #{@rdf_ns}>\n] <>
                 ~S[<rdf:Description rdf:about="http://example.com/S">] <>
                 ~S[<ex:p>Foo</ex:p>] <>
                 ~S[<ns1:p xmlns:ns1="http://example.org/a#" rdf:resource="http://example.com/O"/>] <>
                 ~S[<ns1:p xmlns:ns1="http://example.org/b#" rdf:datatype="http://www.w3.org/2001/XMLSchema#integer">1</ns1:p>] <>
                 ~s[</rdf:Description>\n] <>
                 ~S[</rdf:RDF>]

      assert result |> Decoder.decode!() |> Graph.triples() == Graph.triples(graph)
    end
  end

  test "a type which a prefix doesn't leave an XML name of is written as a property" do
    assert Graph.new({EX.S, RDF.type(), ~I<http://example.com/123>}, prefixes: [ex: EX])
           |> Encoder.encode!() ==
             xml_description(~S[<rdf:type rdf:resource="http://example.com/123"/>])
  end

  test "a type which is not an IRI is written as a property" do
    for {type, property_element} <- [
          {~B"b", ~S[<rdf:type rdf:nodeID="b"/>]},
          {~L"Foo", ~S[<rdf:type>Foo</rdf:type>]}
        ] do
      graph = Graph.new({EX.S, RDF.type(), type}, prefixes: [ex: EX])

      assert (result = Encoder.encode!(graph)) == xml_description(property_element)
      assert graph |> Encoder.stream() |> Enum.at(2) == streamed_description(property_element)
      assert result |> Decoder.decode!() |> Graph.isomorphic?(graph)
    end
  end

  test "an IRI is the name of the node element also beside types which are not IRIs" do
    graph =
      Graph.new(
        [{EX.S, RDF.type(), ~B"b"}, {EX.S, RDF.type(), EX.Class}, {EX.S, RDF.type(), ~L"Foo"}],
        prefixes: [ex: EX]
      )

    description =
      ~S[<ex:Class rdf:about="http://example.com/S">] <>
        ~S[<rdf:type>Foo</rdf:type><rdf:type rdf:nodeID="b"/></ex:Class>]

    assert (result = Encoder.encode!(graph)) ==
             ~S[<?xml version="1.0" encoding="utf-8"?>] <>
               ~S[<rdf:RDF xmlns:ex="http://example.com/" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">] <>
               description <> ~S[</rdf:RDF>]

    assert graph |> Encoder.stream() |> Enum.at(2) == description <> "\n"
    assert result |> Decoder.decode!() |> Graph.isomorphic?(graph)
  end

  describe "syntax terms of RDF/XML" do
    @syntax_terms ~w[RDF ID about parseType resource nodeID datatype Description li] ++
                    ~w[aboutEach aboutEachPrefix bagID]

    test "can't be written as properties" do
      for term <- @syntax_terms do
        graph = Graph.new([{EX.S, EX.p(), EX.O}, {EX.S, rdf(term), EX.O}], prefixes: [ex: EX])
        error = syntax_term_error(term)

        assert Encoder.encode(graph) == {:error, error}

        # already by the call, not when the stream is consumed
        assert_raise EncodeError, Exception.message(error), fn -> Encoder.stream(graph) end
      end
    end

    test "are written as properties, when they are types" do
      for term <- @syntax_terms do
        graph = Graph.new({EX.S, RDF.type(), rdf(term)}, prefixes: [ex: EX])
        property_element = ~s[<rdf:type rdf:resource="#{rdf(term)}"/>]

        assert (result = Encoder.encode!(graph)) == xml_description(property_element)
        assert graph |> Encoder.stream() |> Enum.at(2) == streamed_description(property_element)
        assert result |> Decoder.decode!() |> Graph.triples() == Graph.triples(graph)
      end
    end

    test "leave the name of the node element to another type" do
      for term <- @syntax_terms do
        graph =
          Graph.new([{EX.S, RDF.type(), rdf(term)}, {EX.S, RDF.type(), RDF.NS.RDFS.Class}],
            prefixes: [rdfs: RDF.NS.RDFS]
          )

        description =
          ~S[<rdfs:Class rdf:about="http://example.com/S">] <>
            ~s[<rdf:type rdf:resource="#{rdf(term)}"/></rdfs:Class>]

        assert (result = Encoder.encode!(graph)) ==
                 ~S[<?xml version="1.0" encoding="utf-8"?>] <>
                   ~S[<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" ] <>
                   ~S[xmlns:rdfs="http://www.w3.org/2000/01/rdf-schema#">] <>
                   description <> ~S[</rdf:RDF>]

        assert graph |> Encoder.stream() |> Enum.at(2) == description <> "\n"
        assert result |> Decoder.decode!() |> Graph.triples() == Graph.triples(graph)
      end
    end

    test "are recognized under every prefix of the RDF namespace" do
      # r is used for the RDF namespace here, since it precedes rdf
      prefixes = [ex: EX, r: RDF.NS.RDF]

      assert Graph.new({EX.S, rdf("li"), EX.O}, prefixes: prefixes) |> Encoder.encode() ==
               {:error, syntax_term_error("li")}

      graph = Graph.new({EX.S, RDF.type(), rdf("li")}, prefixes: prefixes)

      description =
        ~S[<rdf:Description rdf:about="http://example.com/S">] <>
          ~S[<r:type rdf:resource="http://www.w3.org/1999/02/22-rdf-syntax-ns#li"/>] <>
          ~S[</rdf:Description>]

      assert (result = Encoder.encode!(graph)) ==
               ~S[<?xml version="1.0" encoding="utf-8"?>] <>
                 ~S[<rdf:RDF xmlns:ex="http://example.com/" ] <>
                 ~S[xmlns:r="http://www.w3.org/1999/02/22-rdf-syntax-ns#" ] <>
                 ~S[xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">] <>
                 description <> ~S[</rdf:RDF>]

      assert graph |> Encoder.stream() |> Enum.at(2) == description <> "\n"
      assert result |> Decoder.decode!() |> Graph.triples() == Graph.triples(graph)
    end

    test "don't affect the other terms of the RDF namespace" do
      graph =
        Graph.new(
          [
            {EX.S, RDF.type(), rdf("Bag")},
            {EX.S, RDF.type(), rdf("Property")},
            {EX.S, rdf("_1"), EX.O},
            {EX.S, rdf("Bag"), EX.O}
          ],
          prefixes: [ex: EX]
        )

      description =
        ~S[<rdf:Bag rdf:about="http://example.com/S">] <>
          ~S[<rdf:Bag rdf:resource="http://example.com/O"/>] <>
          ~S[<rdf:_1 rdf:resource="http://example.com/O"/>] <>
          ~S[<rdf:type rdf:resource="http://www.w3.org/1999/02/22-rdf-syntax-ns#Property"/>] <>
          ~S[</rdf:Bag>]

      assert (result = Encoder.encode!(graph)) ==
               ~S[<?xml version="1.0" encoding="utf-8"?>] <>
                 ~S[<rdf:RDF xmlns:ex="http://example.com/" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">] <>
                 description <> ~S[</rdf:RDF>]

      assert graph |> Encoder.stream() |> Enum.at(2) == description <> "\n"
      assert result |> Decoder.decode!() |> Graph.triples() == Graph.triples(graph)
    end
  end

  test "stream/2" do
    expected_result =
      ~s[<?xml version="1.0" encoding="utf-8"?>\n] <>
        ~S[<rdf:RDF ] <>
        ~S[xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" ] <>
        ~S[xmlns:eric="http://www.w3.org/People/EM/contact#" ] <>
        ~S[xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" ] <>
        ~s[xmlns:rdfs="http://www.w3.org/2000/01/rdf-schema#">\n] <>
        ~S[<rdf:Description rdf:about="http://example.com/Foo">] <>
        ~S[<rdf:type rdf:resource="http://example.com/Bar"/>] <>
        ~S[<rdf:type rdf:resource="http://example.com/Baz"/>] <>
        ~S[<rdfs:comment xml:lang="de">Kommentar</rdfs:comment>] <>
        ~S[<rdfs:comment>Comment</rdfs:comment>] <>
        ~s[</rdf:Description>\n] <>
        ~S[<contact:Person rdf:about="http://www.w3.org/People/EM/contact#me">] <>
        ~S[<contact:fullName>Eric Miller</contact:fullName>] <>
        ~S[<contact:mailbox rdf:resource="mailto:e.miller123(at)example"/>] <>
        ~S[<contact:personalTitle>Dr.</contact:personalTitle>] <>
        ~s[</contact:Person>\n] <>
        ~S[</rdf:RDF>]

    assert Encoder.stream(@example_graph, mode: :iodata)
           |> Enum.to_list()
           |> IO.iodata_to_binary() ==
             expected_result

    string_stream = Encoder.stream(@example_graph, mode: :string)
    assert Enum.all?(string_stream, &is_binary/1)
    assert Enum.join(string_stream) == expected_result
  end

  test "stream/2 with xml_declaration: false option" do
    expected_result =
      ~S[<rdf:RDF ] <>
        ~S[xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" ] <>
        ~S[xmlns:eric="http://www.w3.org/People/EM/contact#" ] <>
        ~S[xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" ] <>
        ~s[xmlns:rdfs="http://www.w3.org/2000/01/rdf-schema#">\n] <>
        ~S[<rdf:Description rdf:about="http://example.com/Foo">] <>
        ~S[<rdf:type rdf:resource="http://example.com/Bar"/>] <>
        ~S[<rdf:type rdf:resource="http://example.com/Baz"/>] <>
        ~S[<rdfs:comment xml:lang="de">Kommentar</rdfs:comment>] <>
        ~S[<rdfs:comment>Comment</rdfs:comment>] <>
        ~s[</rdf:Description>\n] <>
        ~S[<contact:Person rdf:about="http://www.w3.org/People/EM/contact#me">] <>
        ~S[<contact:fullName>Eric Miller</contact:fullName>] <>
        ~S[<contact:mailbox rdf:resource="mailto:e.miller123(at)example"/>] <>
        ~S[<contact:personalTitle>Dr.</contact:personalTitle>] <>
        ~s[</contact:Person>\n] <>
        ~S[</rdf:RDF>]

    assert Encoder.stream(@example_graph, mode: :iodata, xml_declaration: false)
           |> Enum.to_list()
           |> IO.iodata_to_binary() ==
             expected_result

    string_stream = Encoder.stream(@example_graph, mode: :string, xml_declaration: false)
    assert Enum.all?(string_stream, &is_binary/1)
    assert Enum.join(string_stream) == expected_result
  end

  test "the xml_declaration option with a keyword list" do
    graph = Graph.new({EX.S, EX.p(), ~L"Foo"}, prefixes: [ex: EX])

    for {xml_declaration, expected} <- [
          {[version: "1.0"], ~S[<?xml version="1.0"?>]},
          {[version: "1.0", encoding: "UTF-8", standalone: true],
           ~S[<?xml version="1.0" encoding="UTF-8" standalone="yes"?>]}
        ] do
      opts = [xml_declaration: xml_declaration]

      assert String.starts_with?(Encoder.encode!(graph, opts), expected <> "<rdf:RDF ")

      for mode <- [:string, :iodata] do
        assert Enum.at(Encoder.stream(graph, [mode: mode] ++ opts), 0) == expected <> "\n"
      end
    end
  end

  test "stream_support?/0" do
    assert Encoder.stream_support?()
  end

  def xml_description(triples, opts \\ []) do
    subject = Keyword.get(opts, :subject, ~S[rdf:about="http://example.com/S"])

    ~S[<?xml version="1.0" encoding="utf-8"?>] <>
      ~S[<rdf:RDF xmlns:ex="http://example.com/" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">] <>
      ~s[<rdf:Description #{subject}>] <>
      triples <>
      ~S[</rdf:Description>] <>
      ~S[</rdf:RDF>]
  end

  def streamed_description(triples) do
    ~s[<rdf:Description rdf:about="http://example.com/S">#{triples}</rdf:Description>\n]
  end

  def xml_description_with_base(triples, opts \\ []) do
    base = Keyword.get(opts, :base, EX.__base_iri__())
    subject = Keyword.get(opts, :subject, ~S[rdf:about="S"])

    ~S[<?xml version="1.0" encoding="utf-8"?>] <>
      ~s[<rdf:RDF xml:base="#{base}" xmlns:ex="http://example.com/" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">] <>
      ~s[<rdf:Description #{subject}>] <>
      triples <>
      ~S[</rdf:Description>] <>
      ~S[</rdf:RDF>]
  end

  def rdf(term), do: RDF.iri(RDF.__base_iri__() <> term)

  def syntax_term_error(term) do
    %EncodeError{
      format: RDF.XML,
      description:
        "property #{rdf(term)} can't be written in RDF/XML, " <>
          "which reserves it as a term of its syntax"
    }
  end
end
