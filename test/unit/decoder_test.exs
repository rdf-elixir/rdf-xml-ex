defmodule RDF.XML.DecoderTest do
  use ExUnit.Case, async: false

  doctest RDF.XML.Decoder

  alias RDF.XML.Decoder
  alias RDF.{Turtle, Graph}
  alias RDF.Serialization.ParseError

  import RDF.Sigils

  test "single triple with a literal as objects" do
    example_graph =
      """
      @prefix eric:    <http://www.w3.org/People/EM/contact#> .
      @prefix contact: <http://www.w3.org/2000/10/swap/pim/contact#> .
      @prefix rdf:     <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .

      eric:me contact:fullName "Eric Miller" .
      """
      |> Turtle.read_string!()

    assert Decoder.decode("""
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" xmlns:eric="http://www.w3.org/People/EM/contact#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <rdf:Description rdf:about="http://www.w3.org/People/EM/contact#me">
               <contact:fullName>Eric Miller</contact:fullName>
             </rdf:Description>
           </rdf:RDF>
           """) == {:ok, example_graph}
  end

  test "multiple triples with a literals as objects" do
    example_graph =
      """
      @prefix rdf:     <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .
      @prefix eric:    <http://www.w3.org/People/EM/contact#> .
      @prefix contact: <http://www.w3.org/2000/10/swap/pim/contact#> .

      eric:me
        contact:fullName "Eric Miller" ;
        contact:personalTitle "Dr."
      .
      """
      |> Turtle.read_string!()

    assert Decoder.decode("""
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" xmlns:eric="http://www.w3.org/People/EM/contact#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <rdf:Description rdf:about="http://www.w3.org/People/EM/contact#me">
               <contact:fullName>Eric Miller</contact:fullName>
               <contact:personalTitle>Dr.</contact:personalTitle>
             </rdf:Description>
           </rdf:RDF>
           """) == {:ok, example_graph}
  end

  test "language-tagged literals" do
    example_graph =
      """
      @prefix rdf:     <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .
      @prefix rdfs:    <http://www.w3.org/2000/01/rdf-schema#> .
      @prefix eric:    <http://www.w3.org/People/EM/contact#> .

      eric:me rdfs:comment "Foo"@en .
      """
      |> Turtle.read_string!()

    assert Decoder.decode("""
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xmlns:rdfs="http://www.w3.org/2000/01/rdf-schema#" xmlns:eric="http://www.w3.org/People/EM/contact#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <rdf:Description rdf:about="http://www.w3.org/People/EM/contact#me">
               <rdfs:comment xml:lang="en">Foo</rdfs:comment>
             </rdf:Description>
           </rdf:RDF>
           """) == {:ok, example_graph}
  end

  test "datatyped literals" do
    example_graph =
      """
      @prefix rdf:     <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .
      @prefix eric:    <http://www.w3.org/People/EM/contact#> .
      @prefix contact: <http://www.w3.org/2000/10/swap/pim/contact#> .

      eric:me contact:age 42 .
      """
      |> Turtle.read_string!()

    assert Decoder.decode("""
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" xmlns:eric="http://www.w3.org/People/EM/contact#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <rdf:Description rdf:about="http://www.w3.org/People/EM/contact#me">
               <contact:age rdf:datatype="http://www.w3.org/2001/XMLSchema#integer">42</contact:age>
             </rdf:Description>
           </rdf:RDF>
           """) == {:ok, example_graph}
  end

  test "parseType=Literal" do
    assert Decoder.decode("""
           <?xml version="1.0"?>
           <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
            xmlns:ex="http://example.org/stuff/1.0/">
             <rdf:Description rdf:about="http://example.org/item01">
               <ex:prop rdf:parseType="Literal" xmlns:a="http://example.org/a#">
                 <a:Box required="true">
                   <a:widget size="10"/>
                   <a:grommit id="23"/>
                 </a:Box>
               </ex:prop>
             </rdf:Description>
           </rdf:RDF>
           """) ==
             {:ok,
              Graph.new(
                prefixes: [rdf: RDF, ex: "http://example.org/stuff/1.0/"],
                init: {
                  ~I<http://example.org/item01>,
                  ~I<http://example.org/stuff/1.0/prop>,
                  RDF.literal(
                    """

                          <a:Box required="true">
                            <a:widget size="10"/>
                            <a:grommit id="23"/>
                          </a:Box>
                    """ <> "    ",
                    datatype: RDF.XMLLiteral
                  )
                }
              )}
  end

  test "parseType=Other" do
    assert Decoder.decode("""
           <?xml version="1.0"?>
           <rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"
            xmlns:ex="http://example.org/stuff/1.0/">
             <rdf:Description rdf:about="http://example.org/item01">
               <ex:prop rdf:parseType="Other" xmlns:a="http://example.org/a#">
                 <a:Box required="true">
                   <a:widget size="10"/>
                   <a:grommit id="23"/>
                 </a:Box>
               </ex:prop>
             </rdf:Description>
           </rdf:RDF>
           """) ==
             {:ok, Graph.new(prefixes: [rdf: RDF, ex: "http://example.org/stuff/1.0/"])}
  end

  test "single triple with a resource as object with rdf:resource" do
    example_graph =
      """
      @prefix eric:    <http://www.w3.org/People/EM/contact#> .
      @prefix contact: <http://www.w3.org/2000/10/swap/pim/contact#> .
      @prefix rdf:     <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .

      eric:me contact:mailbox <mailto:e.miller123(at)example> .
      """
      |> Turtle.read_string!()

    assert Decoder.decode("""
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" xmlns:eric="http://www.w3.org/People/EM/contact#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <rdf:Description rdf:about="http://www.w3.org/People/EM/contact#me">
               <contact:mailbox rdf:resource="mailto:e.miller123(at)example"/>
             </rdf:Description>
           </rdf:RDF>
           """) == {:ok, example_graph}
  end

  test "description with a resource as object with rdf:resource and additional properties" do
    example_graph =
      """
      @prefix eric:    <http://www.w3.org/People/EM/contact#> .
      @prefix contact: <http://www.w3.org/2000/10/swap/pim/contact#> .
      @prefix rdf:     <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .
      @prefix ex:      <http://example.org/> .

      eric:me contact:mailbox <mailto:e.miller123(at)example> .
      <mailto:e.miller123(at)example>
          a contact:Mailbox ;
          ex:p "foo" .
      """
      |> Turtle.read_string!()

    assert Decoder.decode("""
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xmlns:ex="http://example.org/" xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" xmlns:eric="http://www.w3.org/People/EM/contact#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <rdf:Description rdf:about="http://www.w3.org/People/EM/contact#me">
               <contact:mailbox rdf:resource="mailto:e.miller123(at)example"
                  rdf:type="http://www.w3.org/2000/10/swap/pim/contact#Mailbox"
                  ex:p="foo"
                />
             </rdf:Description>
           </rdf:RDF>
           """) == {:ok, example_graph}
  end

  test "single triple with a resource as object in a nested node" do
    example_graph =
      """
      @prefix eric:    <http://www.w3.org/People/EM/contact#> .
      @prefix contact: <http://www.w3.org/2000/10/swap/pim/contact#> .
      @prefix rdf:     <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .

      eric:me contact:mailbox <mailto:e.miller123(at)example> .
      """
      |> Turtle.read_string!()

    assert Decoder.decode("""
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" xmlns:eric="http://www.w3.org/People/EM/contact#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <rdf:Description rdf:about="http://www.w3.org/People/EM/contact#me">
               <contact:mailbox>
                 <rdf:Description rdf:about="mailto:e.miller123(at)example">
                 </rdf:Description>
               </contact:mailbox>
             </rdf:Description>
           </rdf:RDF>
           """) == {:ok, example_graph}
  end

  @tag skip: "TODO: introduce similar :bnode_gen option as for Turtle/TriG decoders"
  test "nested description of a blank node" do
    example_graph =
      """
      @prefix rdf: <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .
      @prefix ex:  <http://example.com/#> .

      ex:S ex:p1 [ ex:p2 "foo" ] .
      """
      |> Turtle.read_string!()

    assert Decoder.decode("""
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xmlns:ex="http://example.com/#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <rdf:Description rdf:about="http://example.com/#S">
                 <ex:p1 ex:p2="foo" />
             </rdf:Description>
           </rdf:RDF>
           """) == {:ok, example_graph}
  end

  # Note: This tests reification via the ResourcePropertyElt rule which is not covered in the W3C test suite
  test "single reified triple with a resource as object in a nested node" do
    example_graph =
      """
      @prefix eric:    <http://www.w3.org/People/EM/contact#> .
      @prefix contact: <http://www.w3.org/2000/10/swap/pim/contact#> .
      @prefix rdf:     <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .

      eric:me contact:mailbox <mailto:e.miller123(at)example> .

      <#reify> a rdf:Statement ;
          rdf:subject eric:me ;
          rdf:predicate contact:mailbox ;
          rdf:object <mailto:e.miller123(at)example> .
      """
      |> Turtle.read_string!(base: "http://example.org/")

    assert Decoder.decode(
             """
             <?xml version="1.0" encoding="utf-8"?>
             <rdf:RDF xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" xmlns:eric="http://www.w3.org/People/EM/contact#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
               <rdf:Description rdf:about="http://www.w3.org/People/EM/contact#me">
                 <contact:mailbox rdf:ID="reify">
                   <rdf:Description rdf:about="mailto:e.miller123(at)example">
                   </rdf:Description>
                 </contact:mailbox>
               </rdf:Description>
             </rdf:RDF>
             """,
             base: "http://example.org/#"
           ) == {:ok, example_graph}
  end

  test "short description form" do
    example_graph =
      """
      @prefix eric:    <http://www.w3.org/People/EM/contact#> .
      @prefix contact: <http://www.w3.org/2000/10/swap/pim/contact#> .
      @prefix rdf:     <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .

      eric:me
        a contact:Person ;
        contact:fullName "Eric Miller" .
      """
      |> Turtle.read_string!()

    assert Decoder.decode("""
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" xmlns:eric="http://www.w3.org/People/EM/contact#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <contact:Person rdf:about="http://www.w3.org/People/EM/contact#me" contact:fullName="Eric Miller" />
           </rdf:RDF>
           """) == {:ok, example_graph}
  end

  test "multiple triples in separate rdf:Descriptions with literals and URIs as objects" do
    example_graph =
      """
      @prefix rdf:     <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .
      @prefix eric:    <http://www.w3.org/People/EM/contact#> .
      @prefix contact: <http://www.w3.org/2000/10/swap/pim/contact#> .

      eric:me
        rdf:type contact:Person ;
        contact:fullName "Eric Miller" ;
        contact:mailbox <mailto:e.miller123(at)example> ;
        contact:personalTitle "Dr."
      .
      """
      |> Turtle.read_string!()

    assert Decoder.decode("""
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" xmlns:eric="http://www.w3.org/People/EM/contact#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <rdf:Description rdf:about="http://www.w3.org/People/EM/contact#me">
               <contact:fullName>Eric Miller</contact:fullName>
             </rdf:Description>
             <rdf:Description rdf:about="http://www.w3.org/People/EM/contact#me">
               <contact:mailbox rdf:resource="mailto:e.miller123(at)example"/>
             </rdf:Description>
             <rdf:Description rdf:about="http://www.w3.org/People/EM/contact#me">
               <contact:personalTitle>Dr.</contact:personalTitle>
             </rdf:Description>
             <rdf:Description rdf:about="http://www.w3.org/People/EM/contact#me">
               <rdf:type rdf:resource="http://www.w3.org/2000/10/swap/pim/contact#Person"/>
             </rdf:Description>
           </rdf:RDF>
           """) == {:ok, example_graph}
  end

  test "property attributes" do
    example_graph =
      """
      @prefix eric:    <http://www.w3.org/People/EM/contact#> .
      @prefix contact: <http://www.w3.org/2000/10/swap/pim/contact#> .
      @prefix rdf:     <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .

      eric:me contact:fullName "Eric Miller" .
      """
      |> Turtle.read_string!()

    assert Decoder.decode("""
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" xmlns:eric="http://www.w3.org/People/EM/contact#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <rdf:Description rdf:about="http://www.w3.org/People/EM/contact#me" contact:fullName="Eric Miller">
             </rdf:Description>
           </rdf:RDF>
           """) == {:ok, example_graph}
  end

  test "unprefixed element names are resolved against the default namespace" do
    example_graph =
      """
      @prefix :    <http://example.org/ont#> .
      @prefix rdf: <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .

      <http://example.org/x> a :SomeClass ;
          :name "x" ;
          <http://example.org/other#name> "y" .
      """
      |> Turtle.read_string!()

    assert Decoder.decode("""
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xmlns="http://example.org/ont#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <SomeClass rdf:about="http://example.org/x">
               <name>x</name>
               <name xmlns="http://example.org/other#">y</name>
             </SomeClass>
           </rdf:RDF>
           """) == {:ok, example_graph}
  end

  test "the default namespace doesn't apply to attribute names" do
    example_graph =
      """
      @prefix :    <http://example.org/ont#> .
      @prefix rdf: <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .

      <http://example.org/x> a :SomeClass .
      """
      |> Turtle.read_string!()

    assert Decoder.decode("""
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xmlns="http://example.org/ont#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <SomeClass rdf:about="http://example.org/x" name="x" xml:space="preserve" />
           </rdf:RDF>
           """) == {:ok, example_graph}
  end

  test "RDF syntax terms in the default namespace" do
    example_graph =
      """
      @prefix : <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .

      _:b0 a :Seq ; :_1 "bar" .
      """
      |> Turtle.read_string!()

    assert Decoder.decode(
             """
             <?xml version="1.0" encoding="utf-8"?>
             <RDF xmlns="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
               <Seq>
                 <li>bar</li>
               </Seq>
             </RDF>
             """,
             bnode_prefix: "b"
           ) == {:ok, example_graph}
  end

  test "an empty default namespace declaration removes the default namespace" do
    assert Decoder.decode("""
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xmlns="http://example.org/ont#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <SomeClass rdf:about="http://example.org/x">
               <name xmlns="">x</name>
             </SomeClass>
           </rdf:RDF>
           """) ==
             {:error,
              %ParseError{
                format: RDF.XML,
                line: 4,
                description:
                  "can't resolve name name to URI reference; provide a xmlns declaration"
              }}
  end

  test "the IRIs of short element names are stored on the heap" do
    xml =
      ~S[<rdf:RDF xmlns:ex="http://example.com/" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">] <>
        ~S[<ex:C rdf:nodeID="s"><ex:p/></ex:C></rdf:RDF>]

    # in a process of its own, since the binaries a process refers to are looked at
    task =
      Task.async(fn ->
        iris =
          for {_, p, o} <- xml |> Decoder.decode!() |> Graph.triples(),
              %RDF.IRI{value: value} <- [p, o],
              do: value

        :erlang.garbage_collect()
        {Process.info(self(), :binary), Enum.sort(iris)}
      end)

    assert {{:binary, binaries}, iris} = Task.await(task)

    assert iris == [
             "http://example.com/C",
             "http://example.com/p",
             "http://www.w3.org/1999/02/22-rdf-syntax-ns#type"
           ]

    # only the document itself
    assert Enum.map(binaries, fn {_, size, _} -> size end) -- [byte_size(xml)] == []
  end

  test "the xml:base is stored in the base_uri field of the graph" do
    base = "http://www.w3.org/People/EM/contact"

    example_graph =
      """
      @base <#{base}> .
      @prefix contact: <http://www.w3.org/2000/10/swap/pim/contact#> .
      @prefix rdf:     <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .

      <#me> contact:fullName "Eric Miller" .
      """
      |> Turtle.read_string!()

    assert Decoder.decode("""
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xml:base="#{base}" xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <rdf:Description rdf:about="#me" contact:fullName="Eric Miller">
             </rdf:Description>
           </rdf:RDF>
           """) == {:ok, example_graph}
  end

  test "use of relative URIs without a base results in an error" do
    assert {:error, %ParseError{format: RDF.XML, line: 3}} =
             Decoder.decode("""
             <?xml version="1.0" encoding="utf-8"?>
             <rdf:RDF xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" xmlns:eric="http://www.w3.org/People/EM/contact#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
               <rdf:Description rdf:about="#me" contact:fullName="Eric Miller">
               </rdf:Description>
             </rdf:RDF>
             """)
  end

  test "an invalid base option results in an error" do
    xml = ~S[<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"/>]
    error = %ParseError{format: RDF.XML, description: "invalid base URI: http://a#b#c"}

    assert Decoder.decode(xml, base: "http://a#b#c") == {:error, error}
    assert Decoder.decode_from_stream([xml], base: "http://a#b#c") == {:error, error}

    assert_raise ParseError, "RDF/XML parse error: invalid base URI: http://a#b#c", fn ->
      Decoder.decode!(xml, base: "http://a#b#c")
    end
  end

  test "text between elements results in an error" do
    for {xml, element} <- [
          {~S[<rdf:Description rdf:about="http://example.com/S"/>text], "rdf:RDF"},
          {~S[<rdf:Description><ex:p>Foo</ex:p>text</rdf:Description>], "rdf:Description"}
        ] do
      assert Decoder.decode(
               ~S[<rdf:RDF xmlns:ex="http://example.com/" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">] <>
                 xml <> ~S[</rdf:RDF>]
             ) ==
               {:error,
                %ParseError{
                  format: RDF.XML,
                  line: 1,
                  description: "unexpected characters in element #{element}: text"
                }}
    end
  end

  test "a rdf:ID which doesn't result in a valid IRI results in an error" do
    assert Decoder.decode(
             ~S[<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"><rdf:Description rdf:ID="a b"/></rdf:RDF>],
             base: "http://example.com/"
           ) ==
             {:error,
              %ParseError{
                format: RDF.XML,
                description: ~S[Invalid IRI: "http://example.com/#a b"]
              }}
  end

  test "multiple node elements in a property element result in an error" do
    for {space, line} <- [{"", 1}, {"\n  ", 4}] do
      error = %ParseError{
        format: RDF.XML,
        line: line,
        description: "property element ex:p contains more than one node element"
      }

      xml =
        ~S[<rdf:RDF xmlns:ex="http://example.com/" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">] <>
          ~S[<rdf:Description rdf:about="http://example.com/S">] <>
          Enum.join(
            [
              ~S[<ex:p>],
              ~S[<rdf:Description rdf:about="http://example.com/O1"/>],
              ~S[<rdf:Description rdf:about="http://example.com/O2"/>],
              ~S[</ex:p>]
            ],
            space
          ) <>
          ~S[</rdf:Description></rdf:RDF>]

      assert Decoder.decode(xml) == {:error, error}

      assert_raise ParseError, Exception.message(error), fn -> Decoder.decode!(xml) end
    end
  end

  test "an unfinished comment or processing instruction before the root element results in an error" do
    # the error of the decoder, as long as Saxy raises here instead of returning one of its own
    error = %ParseError{
      format: RDF.XML,
      description:
        "unexpected end of input or invalid UTF-8 in a comment or processing instruction " <>
          "before the root element"
    }

    for xml <- [
          "<!-- c",
          "<?p x",
          "<!DOCTYPE a> <?p x",
          # a byte which is not UTF-8, as in the header of a Latin-1 document
          <<"<!-- ", 0xE9, " --><x/>">>
        ] do
      assert Decoder.decode(xml) == {:error, error}
      assert Decoder.decode_from_stream([xml]) == {:error, error}
      assert Decoder.decode_from_stream(for <<byte <- xml>>, do: <<byte>>) == {:error, error}

      assert_raise ParseError, Exception.message(error), fn -> Decoder.decode!(xml) end
    end
  end

  test "a CaseClauseError which is not raised by the XML parser itself is not turned into a parse error" do
    stream = Stream.map(["<rdf:RDF"], fn _ -> raise CaseClauseError, term: :other end)

    assert_raise CaseClauseError, fn -> Decoder.decode_from_stream(stream) end
  end

  describe "the line of an error" do
    @xmlns ~S[xmlns:ex="http://example.com/" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"]

    for {name, xml, line, description} <- [
          {"in the XML syntax", ["<rdf:RDF #{@xmlns}>\n", "<rdf:Description>\n", "</ex:S>\n"], 3,
           ~S[unexpected ending tag "ex:S", expected tag: "rdf:Description"]},
          {"in the RDF/XML grammar",
           ["<rdf:RDF #{@xmlns}>\n", ~s[<rdf:Description\n], ~s[ rdf:bagID="b">\n]], 3,
           "rdf:bagID not supported in RDF/XML 1.1"},
          {"at the end of the document", ["<rdf:RDF #{@xmlns}>\n", "<rdf:Description>"], 2,
           "unexpected end of input, expected token: :content"},
          {"at the end of a document which ends with a line break",
           ["<rdf:RDF #{@xmlns}>\n", "<rdf:Description>\n"], 2,
           "unexpected end of input, expected token: :chardata"},
          {"in an empty document", [], 1, "unexpected end of input, expected token: :lt"}
        ] do
      test name do
        error = %ParseError{
          format: RDF.XML,
          line: unquote(line),
          description: unquote(description)
        }

        assert unquote(xml) |> Enum.join() |> Decoder.decode() == {:error, error}
        assert Decoder.decode_from_stream(unquote(xml)) == {:error, error}
      end
    end
  end

  @tag skip:
         "TODO: unfortunately Saxy doesn't raise an error but silently ignores the first occurrences"
  test "multiple occurrences of the same attribute in an element lead to an error" do
    assert {:error, _} =
             Decoder.decode("""
             <?xml version="1.0" encoding="utf-8"?>
             <rdf:RDF xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" xmlns:eric="http://www.w3.org/People/EM/contact#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
               <rdf:Description rdf:about="http://www.w3.org/People/EM/contact#me" contact:fullName="Eric Miller" contact:fullName="Foo">
               </rdf:Description>
             </rdf:RDF>
             """)
  end

  test "unresolved branching bug (2021-03-05)" do
    assert {:ok, _} =
             Decoder.decode("""
             <?xml version="1.0" encoding="UTF-8"?>
             <rdf:RDF
                 xmlns:ex="http://example.com/#"
                 xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
                 <ex:Foo rdf:about="http://exmple.com/#Thing">
                     <ex:foo></ex:foo>
                     <ex:bar></ex:bar>
                     <ex:baz>foo</ex:baz>
                 </ex:Foo>
             </rdf:RDF>
             """)
  end

  test "decode_from_stream/2" do
    example_graph =
      """
      @prefix rdf:     <http://www.w3.org/1999/02/22-rdf-syntax-ns#> .
      @prefix eric:    <http://www.w3.org/People/EM/contact#> .
      @prefix contact: <http://www.w3.org/2000/10/swap/pim/contact#> .

      eric:me
        contact:fullName "Eric Miller" ;
        contact:personalTitle "Dr."
      .
      """
      |> Turtle.read_string!()

    assert """
           <?xml version="1.0" encoding="utf-8"?>
           <rdf:RDF xmlns:contact="http://www.w3.org/2000/10/swap/pim/contact#" xmlns:eric="http://www.w3.org/People/EM/contact#" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">
             <rdf:Description rdf:about="http://www.w3.org/People/EM/contact#me">
               <contact:fullName>Eric Miller</contact:fullName>
               <contact:personalTitle>Dr.</contact:personalTitle>
             </rdf:Description>
           </rdf:RDF>
           """
           |> string_to_stream()
           |> Decoder.decode_from_stream() == {:ok, example_graph}
  end

  test "stream_support?/0" do
    assert Decoder.stream_support?()
  end

  defp string_to_stream(string) do
    {:ok, pid} = StringIO.open(string)
    IO.binstream(pid, :line)
  end
end
