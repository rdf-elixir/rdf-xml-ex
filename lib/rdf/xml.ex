defmodule RDF.XML do
  @moduledoc """
  An implementation of the RDF 1.1 XML Syntax.

  It is implemented as a `RDF.Serialization.Format`, so it can be used like any other
  serialization format of RDF.ex.

      graph = RDF.XML.read_file!("file.rdf")
      RDF.XML.write_file!(graph, "file.rdf")

  For a description of the capabilities and options (which can be passed also to
  the `read` and `write` functions) see `RDF.XML.Decoder` and `RDF.XML.Encoder`.

  Files are read and written through a stream by default, which is faster and needs less
  memory for most large documents. Every description is written on a line of its own then,
  while the `stream: false` option of the `write_file` functions writes the document in a
  single line.

  For more on the RDF-XML format see <http://www.w3.org/TR/rdf-syntax-grammar/>.
  """

  use RDF.Serialization.Format,
    name: :rdf_xml,
    name_aliases: ["rdfxml", "rdf/xml", "xml"],
    label: "RDF/XML",
    iri: "http://www.w3.org/ns/formats/RDF_XML",
    media_types: ["application/rdf+xml"],
    extensions: ["rdf", "owl"],
    structure_type: :graph,
    rdf_star_support: false
end
