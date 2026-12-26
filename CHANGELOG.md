# Change Log

All notable changes to this project will be documented in this file.
This project adheres to [Semantic Versioning](http://semver.org/) and
[Keep a CHANGELOG](http://keepachangelog.com).


## Unreleased

This version requires RDF.ex 4.0 and adopts its new contract for serialization formats.

### Added

- the metadata and capability functions of the serialization formats of RDF.ex 4.0 on
  `RDF.XML`, e.g. `label/0`, `structure_type/0` or `write_stream_support?/0`
- the format is also found by the names `"rdfxml"`, `"rdf/xml"` and `"xml"` and by the
  file extension `owl`, so that e.g. `RDF.read_file("ontology.owl")` works
- the write functions accept every `RDF.Data.Source`, i.e. also an `RDF.Description` or
  an `RDF.Dataset`, and lists and streams of statements. Writing a dataset with named
  graphs requires the option `on_named_graphs: :merge`.
- the options of the decoder and encoder are declared and available with `options/0` on
  `RDF.XML.Decoder` and `RDF.XML.Encoder`
- the errors of the decoder contain the line of the document or, when reading from a
  stream, the number of the stream element
- graphs with properties in namespaces which none of the prefixes covers can be encoded:
  the encoder declares these namespaces under generated prefixes (`ns1`, `ns2` etc.),
  where it returned an error before

### Changed

- `RDF.XML.id/0` was renamed to `RDF.XML.iri/0`
- a document which can't be parsed is always answered with an
  `RDF.Serialization.ParseError`, where it was an `RDF.XML.ParseError` or a
  `Saxy.ParseError` before. `RDF.XML.ParseError` was removed; what its `:message` and
  `:help` fields contained is in the `:description` field now.
- a property which can't be written in RDF/XML is answered with an
  `RDF.Serialization.EncodeError`, where it was an `RDF.XML.EncodeError` before, which was
  removed. It is raised by `write_stream/2` itself instead of while the stream is consumed,
  unless the `:producer` returns a lazy stream. So `write_file/3` and `write_file!/3` neither
  create nor overwrite the file then.
- the options of the read and write functions are validated: a value of another type than
  the declared one and an option which is given more than once raise a
  `NimbleOptions.ValidationError`, and so does an unknown option on the functions of
  `RDF.XML`
- the `:producer` function always gets an `RDF.Graph`, to which the write functions convert
  the given data. Data which can't be converted is an error, also with a `:producer` which
  would be able to handle it; call `RDF.XML.Encoder.encode/2` or `RDF.XML.Encoder.stream/2`
  directly in this case.
- writing data with quoted triples returns an `RDF.Serialization.RDFStarUnsupportedError`,
  where it raised a `FunctionClauseError` before
- reading a file which is not valid UTF-8 returns an
  `RDF.Serialization.InvalidEncodingError`, where it returned an `IO.StreamError` or, with
  `stream: false`, an error which was not an exception before
- `write_file/3` writes the file through a stream by default, like `write_file!/3` already
  did, since this is faster and needs less memory for large documents. So every description
  is written on a line of its own now, where the document was written in a single line
  before; use the `stream: false` option to get the previous output.
- writing is faster, and so is reading large documents

### Fixed

- an invalid `:base` option raised an error on the non-bang functions of the decoder,
  instead of returning it
- a property element with more than one node element, text between the elements of a
  document and some invalid `rdf:ID` values raised errors of other kinds, instead of
  returning a parse error
- a document which ends within a comment or a processing instruction before the root
  element, e.g. after an aborted download, raised the `CaseClauseError` of Saxy when read
  from a string or a stream, instead of returning a parse error; so did a byte there which
  is not valid UTF-8
- the encoder used a prefix also when the rest of the IRI of a property or type is not a
  valid name of an XML element (e.g. `ex:123`), so that the produced document was not
  well-formed
- the encoder wrote a property or type under another IRI, when its IRI repeats the
  namespace of a prefix: with the prefix `ex` for `http://example.com/` the property
  `http://example.com/http://example.com/p` was written as `ex:p`
- a blank node as a property raised a `FunctionClauseError` when encoding, instead of
  returning an error
- a blank node or a literal as an `rdf:type` raised a `FunctionClauseError` when encoding,
  so that such a graph could not be written at all; these types are written as `rdf:type`
  property elements now
- the encoder used the terms which RDF/XML reserves for its syntax (e.g. `rdf:about`,
  `rdf:Description` or `rdf:li`) as names of elements, when they occurred as a property or
  as a type, so that the produced document was rejected by parsers or read back as other
  triples. Such a type is written as an `rdf:type` property element now, and such a
  property, which can't be written in RDF/XML, returns an `RDF.Serialization.EncodeError`.
- the encoder chose between several prefixes which fit a property or type, e.g. two prefixes
  for the same namespace, by their internal order, so that the same graph could be written
  in different ways; it uses the first in alphabetical order now
- the `:xml_declaration` option of the encoder was ignored by the write functions which use
  a stream, when given as a keyword list
- `use_rdf_id: nil` raised a `FunctionClauseError` when encoding to a stream


[Compare v1.2.2...HEAD](https://github.com/rdf-elixir/rdf-xml-ex/compare/v1.2.2...HEAD)



## v1.2.2 - 2026-10-28

Elixir versions < 1.16 are no longer supported.

### Fixed

- default namespace declarations weren't applied to unprefixed element names, so 
  documents using them failed to decode
  (see [#2](https://github.com/rdf-elixir/rdf-xml-ex/issues/2))
- RDF syntax elements (e.g. `rdf:Description` or `rdf:li`) were only recognized with 
  the `rdf` prefix, but not via the default namespace or another prefix
- the encoder produced an invalid `xmlns:` declaration for the empty prefix (e.g. from 
  a Turtle `@prefix :` declaration) instead of a default namespace declaration
- the encoder didn't declare the `rdf` namespace prefix when it wasn't part of the 
  prefixes (e.g. of a graph read from a Turtle document without a `rdf` prefix 
  declaration), so the produced document wasn't parsable


[Compare v1.2.1...v1.2.2](https://github.com/rdf-elixir/rdf-xml-ex/compare/v1.2.1...v1.2.2)



## v1.2.1 - 2026-03-19

Elixir versions < 1.15 and OTP version < 24 are no longer supported.

### Added

- optimization of `rdf:ID`/`rdf:nodeID` handling


[Compare v1.2.0...v1.2.1](https://github.com/rdf-elixir/rdf-xml-ex/compare/v1.2.0...v1.2.1)



## v1.2.0 - 2024-08-07

This version upgrades to RDF.ex v2.0.

Elixir versions < 1.13 and OTP version < 23 are no longer supported.


[Compare v1.1.1...v1.2.0](https://github.com/rdf-elixir/rdf-xml-ex/compare/v1.1.1...v1.2.0)



## v1.1.1 - 2024-03-18

### Added 

- optimizations of relative URI resolution against the base URI 
  (in non-`rdf:ID` cases)  


[Compare v1.1.0...v1.1.1](https://github.com/rdf-elixir/rdf-xml-ex/compare/v1.1.0...v1.1.1)



## v1.1.0 - 2024-01-16

Elixir versions < 1.12 are no longer supported

### Added

- option `:xml_declaration` on `RDF.XML.encode/2` and `RDF.XML.stream/2` to
  customize or omit the generation of the XML declaration

### Fixed

- inconsistent encodings with OTP 26 by generally enforcing alphanumeric 
  ordering of namespace declarations during encoding


[Compare v1.0.0...v1.1.0](https://github.com/rdf-elixir/rdf-xml-ex/compare/v1.0.0...v1.1.0)



## v1.0.0 - 2022-11-03

This version is just upgraded to RDF.ex v1.0.

Elixir versions < 1.11 are no longer supported

[Compare v0.1.5...v1.0.0](https://github.com/rdf-elixir/rdf-xml-ex/compare/v0.1.5...v1.0.0)



## v0.1.5 - 2021-12-23

This version just fixes the RDF.ex dependency specification to support RDF.ex v0.10.

Elixir versions < 1.10 are no longer supported


[Compare v0.1.4...v0.1.5](https://github.com/rdf-elixir/rdf-xml-ex/compare/v0.1.4...v0.1.5)



## v0.1.4 - 2021-05-21

### Fixed

- encoding of typed literals failed when a base URI was present


[Compare v0.1.3...v0.1.4](https://github.com/rdf-elixir/rdf-xml-ex/compare/v0.1.3...v0.1.4)



## v0.1.3 - 2021-03-12

### Added

- the `:use_rdf_id` option of the encoder now accepts a function which allows determining
  for every `RDF.Description` individually if it should be encoded with `rdf:ID`  

### Fixed

- a bug in the decoder introduced by the changes in the last version causing production
  of erroneous empty strings as objects when property attributes on a nested blank nodes 
  are used


[Compare v0.1.2...v0.1.3](https://github.com/rdf-elixir/rdf-xml-ex/compare/v0.1.2...v0.1.3)



## v0.1.2 - 2021-03-09

### Fixed

- a bug which prevented some valid RDF/XML serializations from successful decoding 


[Compare v0.1.1...v0.1.2](https://github.com/rdf-elixir/rdf-xml-ex/compare/v0.1.1...v0.1.2)



## v0.1.1 - 2021-02-12

### Changed

- the `xml:base` specified on the `rdf:RDF` element is stored in the `base_uri`
  field of the decoded `RDF.Graph` 

### Fixed

- when encoding to a stream in string mode not all elements where strings 
  (some were still iolists) 


[Compare v0.1.0...v0.1.1](https://github.com/rdf-elixir/rdf-xml-ex/compare/v0.1.0...v0.1.1)



## v0.1.0 - 2020-11-16

Initial release
