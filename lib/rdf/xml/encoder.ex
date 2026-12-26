defmodule RDF.XML.Encoder do
  @base_type [
    type: {:or, [:string, :atom, {:struct, RDF.IRI}, {:struct, URI}]},
    type_doc: "`t:RDF.IRI.coercible/0`"
  ]

  @options [
    base:
      @base_type ++
        [
          doc: """
          Allows to specify the base URI to be used for a `xml:base` declaration.
          If not specified the one from the given graph is used or if there is also none
          specified for the graph the `RDF.default_base_iri/0`.
          """
        ],
    base_iri: @base_type ++ [doc: "An alias for `:base`."],
    prefixes: [
      type: :any,
      doc: """
      Allows to specify the prefixes to be used as a `RDF.PrefixMap` or anything from
      which a `RDF.PrefixMap` can be created with `RDF.PrefixMap.new/1`.
      If not specified the ones from the given graph are used or if these are also not
      present the `RDF.default_prefixes/0`.
      When several prefixes fit an IRI, the first in alphabetical order is used.
      Namespaces of properties which are missing are declared under generated prefixes.
      See below.
      """
    ],
    implicit_base: [
      type: {:or, [:boolean, nil]},
      type_doc: "`t:boolean/0`",
      doc: """
      Allows to specify that the used base URI should not be encoded in the generated
      serialization. The default is `false`.
      """
    ],
    use_rdf_id: [
      type: {:or, [:boolean, {:fun, 1}, nil]},
      type_doc: "`t:boolean/0` | `(RDF.Description.t() -> boolean)`",
      doc: """
      Allows to determine if `rdf:ID` should be used when possible. You can either
      provide a boolean value or a function which should return a boolean value for a
      given `RDF.Description`. The default is `false`.
      """
    ],
    xml_declaration: [
      type: {:or, [:boolean, :keyword_list]},
      type_doc: "`t:boolean/0` | `t:keyword/0`",
      doc: """
      Allows to specify the XML declaration. Possible values:
      - `true`: produces the default `<?xml version="1.0" encoding="utf-8"?>` declaration
      - `false`: omits the XML declaration
      - a keyword list as supported for the `prolog` argument of `Saxy.encode!/2`

      The default is `true`.
      """
    ],
    producer: [
      type: {:or, [{:fun, 1}, nil]},
      type_doc: "`(RDF.Graph.t() -> Enumerable.t(RDF.Description.t()))`",
      doc: """
      Allows to provide a producer function, which will get the `RDF.Graph` to be encoded
      and should produce a stream of the descriptions to be encoded. See below.
      """
    ]
  ]

  @moduledoc """
  An encoder for RDF/XML serializations of RDF.ex data structures.

  As for all encoders of `RDF.Serialization.Format`s, you normally won't use these
  functions directly, but via one of the `write_` functions on the `RDF.XML` format
  module or the generic `RDF.Serialization` module.

  ## Options

  #{NimbleOptions.docs(@options)}

  ## Namespaces of properties

  RDF/XML writes a property as an XML element, for whose name a namespace must be declared.
  When none of the prefixes fits, the IRI is split before the longest XML name at its end
  and the namespace is declared under a generated prefix: `ns1`, `ns2` etc.

      iex> RDF.Graph.new(EX.S |> EX.p(EX.O))
      ...> |> RDF.XML.write_string!(prefixes: [])
      ~S(<?xml version="1.0" encoding="utf-8"?><rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" xmlns:ns1="http://example.com/">\
  <rdf:Description rdf:about="http://example.com/S"><ns1:p rdf:resource="http://example.com/O"/></rdf:Description>\
  </rdf:RDF>)

  A property without such a name at its end, e.g. `http://example.com/123`, can't be written
  in RDF/XML at all, which is an `RDF.Serialization.EncodeError`. The same holds for the
  properties which RDF/XML reserves as terms of its syntax: `rdf:RDF`, `rdf:ID`, `rdf:about`,
  `rdf:parseType`, `rdf:resource`, `rdf:nodeID`, `rdf:datatype`, `rdf:Description`, `rdf:li`,
  `rdf:aboutEach`, `rdf:aboutEachPrefix` and `rdf:bagID`.

  ## Producer functions

  The `:producer` option allows you to control the order of the descriptions, apply
  filters etc.

      iex> RDF.Graph.new([
      ...>   EX.S1 |> EX.p1(EX.O1),
      ...>   EX.S2 |> EX.p2(EX.O2),
      ...> ])
      ...> |> RDF.XML.write_string!(
      ...>     prefixes: [ex: EX],
      ...>     producer: fn graph ->
      ...>       {first, rest} = RDF.Graph.pop(graph, EX.S2)
      ...>       Stream.concat([first], RDF.Graph.descriptions(rest))
      ...>     end)
      ~S(<?xml version="1.0" encoding="utf-8"?><rdf:RDF xmlns:ex="http://example.com/" xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#">\
  <rdf:Description rdf:about="http://example.com/S2"><ex:p2 rdf:resource="http://example.com/O2"/></rdf:Description>\
  <rdf:Description rdf:about="http://example.com/S1"><ex:p1 rdf:resource="http://example.com/O1"/></rdf:Description>\
  </rdf:RDF>)

  When the function returns a lazy stream like in this example, its properties are not known
  before it is consumed, which makes two differences on `stream/2`: generated prefixes are
  declared on the property elements, and a property which can't be written raises in the
  middle of the stream. A file which is written through it is incomplete then. Return a
  list or use the `stream: false` option to avoid this.
  """

  # Streaming is preferred, since files are written faster with it and with a lower memory peak.
  use RDF.Serialization.Encoder, streaming: :preferred, options: @options

  alias RDF.{Description, Graph, Dataset, IRI, BlankNode, Literal, LangString, XSD, PrefixMap}
  alias RDF.Serialization.EncodeError
  alias RDF.XML.{Decoder, NCName}
  import RDF.Utils
  import Saxy.XML

  @rdf_ns RDF.NS.RDF.__base_iri__()

  # The syntaxTerms and oldTerms of the grammar as IRIs, since the RDF namespace can be bound
  # to any prefix. None of them can be written as the name of an element: the grammar excludes
  # them from the names of node elements and of property elements, except for a node element
  # rdf:Description, which is the one without a type, and a property element rdf:li, which
  # stands for rdf:_n.
  @syntax_terms Enum.map(
                  ["rdf:Description", "rdf:li"] ++
                    Decoder.core_syntax_terms() ++ Decoder.old_terms(),
                  fn "rdf:" <> name -> @rdf_ns <> name end
                )

  @doc """
  Encodes the given RDF `data` structure to an RDF/XML string.

  The result is returned in an `:ok` tuple or an `:error` tuple in case of an error.

  For a description of the available options see the [module documentation](`RDF.XML.Encoder`).
  """
  @impl RDF.Serialization.Encoder
  @spec encode(Graph.t(), keyword) :: {:ok, String.t()} | {:error, Exception.t()}
  def encode(data, opts \\ []) do
    base = Keyword.get(opts, :base, Keyword.get(opts, :base_iri)) |> base_iri(data)
    prefixes = Keyword.get(opts, :prefixes) |> prefixes(data)
    use_rdf_id = Keyword.get(opts, :use_rdf_id) || false
    descriptions = data |> descriptions(opts) |> Enum.to_list()

    with {:ok, property_name, generated_prefixes} <- property_names(descriptions, prefixes),
         {:ok, elements} <-
           map_while_ok(descriptions, &description(&1, base, prefixes, use_rdf_id, property_name)) do
      {:ok,
       "rdf:RDF"
       |> element(ns_declarations(prefixes, generated_prefixes, base, opts), elements)
       |> Saxy.encode!(xml_declaration(opts))}
    end
  end

  @doc """
  Encodes the given RDF `data` structure to an RDF/XML stream.

  By default, the RDF/XML stream will emit single line strings for each of the
  descriptions in the given `data`. But you can also receive the serialized RDF/XML
  description as IO lists aka iodata by setting the `:mode` option to `:iodata`.

  For a description of the other available options see the [module documentation](`RDF.XML.Encoder`).
  """
  @impl RDF.Serialization.Encoder
  @spec stream(Graph.t(), keyword) :: Enumerable.t()
  def stream(data, opts \\ []) do
    base = Keyword.get(opts, :base, Keyword.get(opts, :base_iri)) |> base_iri(data)
    prefixes = Keyword.get(opts, :prefixes) |> prefixes(data)
    use_rdf_id = Keyword.get(opts, :use_rdf_id) || false
    stream_mode = Keyword.get(opts, :mode, :string)
    descriptions = descriptions(data, opts)

    {property_name, generated_prefixes} =
      case property_names(descriptions, prefixes) do
        {:ok, property_name, generated_prefixes} -> {property_name, generated_prefixes}
        {:error, error} -> raise error
      end

    {rdf_close, rdf_open} =
      Saxy.encode_to_iodata!(
        {"rdf:RDF", ns_declarations(prefixes, generated_prefixes, base, opts),
         [{:characters, "\n"}]}
      )
      |> List.pop_at(-1)

    {rdf_close, rdf_open} =
      if stream_mode == :string do
        {IO.iodata_to_binary(rdf_close), IO.iodata_to_binary(rdf_open)}
      else
        {rdf_close, rdf_open}
      end

    Stream.concat([
      opts |> xml_declaration() |> xml_declaration_line(),
      [rdf_open],
      description_stream(descriptions, base, prefixes, use_rdf_id, property_name, stream_mode),
      [rdf_close]
    ])
  end

  defp descriptions(data, opts) do
    producer = Keyword.get(opts, :producer) || (& &1)

    case producer.(data) do
      %Graph{} = graph -> Graph.descriptions(graph)
      descriptions -> descriptions
    end
  end

  defp xml_declaration(opts) do
    case Keyword.get(opts, :xml_declaration, true) do
      true -> [version: "1.0", encoding: :utf8]
      false -> nil
      xml_declaration when is_list(xml_declaration) -> xml_declaration
    end
  end

  defp xml_declaration_line(nil), do: []

  # Saxy encodes the declaration only together with an element.
  defp xml_declaration_line(xml_declaration) do
    [{"_", [], []} |> Saxy.encode!(xml_declaration) |> String.replace_suffix("<_/>", "\n")]
  end

  defp base_iri(nil, %Graph{base_iri: base}) when not is_nil(base), do: validate_base_iri(base)
  defp base_iri(nil, _), do: RDF.default_base_iri() |> validate_base_iri()
  defp base_iri(base_iri, _), do: base_iri |> IRI.coerce_base() |> validate_base_iri()

  defp validate_base_iri(nil), do: nil

  defp validate_base_iri(base_iri) do
    uri = base_iri |> to_string() |> URI.parse()
    to_string(%{uri | fragment: nil})
  end

  defp prefixes(prefixes, data) do
    prefixes
    |> given_prefix_map(data)
    |> ensure_rdf_prefix()
    |> PrefixMap.to_sorted_list()
  end

  defp given_prefix_map(nil, %Graph{prefixes: prefixes}) when not is_nil(prefixes), do: prefixes

  defp given_prefix_map(nil, %Dataset{} = dataset) do
    prefixes = Dataset.prefixes(dataset)

    if Enum.empty?(prefixes) do
      RDF.default_prefixes()
    else
      prefixes
    end
  end

  defp given_prefix_map(nil, _), do: RDF.default_prefixes()
  defp given_prefix_map(prefixes, _), do: PrefixMap.new(prefixes)

  # The syntax terms are always written with the rdf prefix, so it must be declared
  # even when the given prefixes don't contain it.
  defp ensure_rdf_prefix(prefixes) do
    if PrefixMap.has_prefix?(prefixes, :rdf) do
      prefixes
    else
      PrefixMap.put(prefixes, :rdf, @rdf_ns)
    end
  end

  defp ns_declarations(prefixes, generated_prefixes, base, opts) do
    base_declaration(base, Keyword.get(opts, :implicit_base, false)) ++
      Enum.map(prefixes, &ns_declaration/1) ++
      Enum.map(generated_prefixes, &ns_declaration/1)
  end

  defp base_declaration(base, implicit_base) when is_nil(base) or implicit_base == true, do: []
  defp base_declaration(base, _), do: [{"xml:base", to_string(base)}]

  defp ns_declaration({prefix, namespace}) when prefix in [nil, :""],
    do: {"xmlns", to_string(namespace)}

  defp ns_declaration({prefix, namespace}), do: {"xmlns:#{prefix}", to_string(namespace)}

  # Returns a function for the names of the property elements and the generated prefixes to be
  # declared on the root element. The function returns the name with the declarations, which
  # are needed on the property element itself.
  #
  # The names of all properties are determined before the first description is encoded, since
  # the root element precedes them in a stream. This also makes a property which can't be
  # written an error before a file is opened.
  defp property_names(descriptions, prefixes) when is_list(descriptions) do
    properties = properties(descriptions)

    with {:ok, names} <- map_while_ok(properties, &property_name(&1, prefixes)) do
      # sorted for the same prefixes independent of the order of the descriptions
      namespaces = for({namespace, _} <- names, uniq: true, do: namespace) |> Enum.sort()
      generated_prefixes = Enum.zip(free_prefixes(prefixes), namespaces)
      prefix_by_namespace = Map.new(generated_prefixes, fn {prefix, ns} -> {ns, prefix} end)

      element_names =
        Map.new(Enum.zip(properties, names), fn
          {property, {namespace, local_name}} ->
            {property, {prefix_by_namespace[namespace] <> ":" <> local_name, []}}

          {property, name} ->
            {property, {name, []}}
        end)

      {:ok, &Map.fetch(element_names, &1), generated_prefixes}
    end
  end

  # What a producer returns may be lazy and must not be consumed twice.
  defp property_names(_descriptions, prefixes) do
    [prefix] = prefixes |> free_prefixes() |> Enum.take(1)

    {:ok,
     fn property ->
       case property_name(property, prefixes) do
         {:ok, {namespace, local_name}} ->
           {:ok, {prefix <> ":" <> local_name, [ns_declaration({prefix, namespace})]}}

         {:ok, name} ->
           {:ok, {name, []}}

         error ->
           error
       end
     end, []}
  end

  defp properties(descriptions) do
    for description <- descriptions,
        {property, _} <- description.predications,
        uniq: true,
        do: property
  end

  defp property_name(%IRI{value: value}, _prefixes) when value in @syntax_terms do
    {:error,
     %EncodeError{
       format: RDF.XML,
       description:
         "property #{value} can't be written in RDF/XML, which reserves it as a term of its syntax"
     }}
  end

  defp property_name(%IRI{value: value} = property, prefixes) do
    name = qname(property, prefixes) || NCName.split(value)

    if name do
      {:ok, name}
    else
      {:error,
       %EncodeError{
         format: RDF.XML,
         description:
           "property #{value} can't be written in RDF/XML, " <>
             "since it can't be split into a namespace and an XML name"
       }}
    end
  end

  defp property_name(%BlankNode{} = property, _) do
    {:error,
     %EncodeError{
       format: RDF.XML,
       description: "blank node #{property} can't be written as a property in RDF/XML"
     }}
  end

  # Strings, since atoms are not garbage collected and their number depends on the data.
  defp free_prefixes(prefixes) do
    given = MapSet.new(prefixes, fn {prefix, _} -> to_string(prefix) end)

    1
    |> Stream.iterate(&(&1 + 1))
    |> Stream.map(&"ns#{&1}")
    |> Stream.reject(&(&1 in given))
  end

  @dialyzer {:nowarn_function, description_stream: 6}
  defp description_stream(descriptions, base, prefixes, use_rdf_id, property_name, stream_mode) do
    Stream.map(descriptions, fn description ->
      case description(description, base, prefixes, use_rdf_id, property_name) do
        {:ok, simple_form} when stream_mode == :string ->
          Saxy.encode!(simple_form) <> "\n"

        {:ok, simple_form} when stream_mode == :iodata ->
          [Saxy.encode_to_iodata!(simple_form) | "\n"]

        {:error, error} ->
          raise error
      end
    end)
  end

  defp description(%Description{} = description, base, prefixes, use_rdf_id, property_name) do
    {type_node, stripped_description} = type_node(description, prefixes)

    with {:ok, predications} <- predications(stripped_description, base, property_name) do
      {:ok,
       element(
         type_node || "rdf:Description",
         [description_id(description.subject, base, use_rdf_id, description)],
         predications
       )}
    end
  end

  # A type which can't be the name of the node element stays in the description and is written
  # as an rdf:type property element, which is possible for every type.
  defp type_node(description, prefixes) do
    description
    |> Description.get(RDF.type())
    |> List.wrap()
    |> Enum.find_value(fn
      %IRI{value: iri} = type when iri not in @syntax_terms ->
        if qname = qname(type, prefixes) do
          {qname, type}
        end

      _ ->
        nil
    end)
    |> case do
      nil -> {nil, description}
      {qname, type} -> {qname, Description.delete(description, {RDF.type(), type})}
    end
  end

  defp description_id(%BlankNode{value: bnode}, _base, _, _) do
    {"rdf:nodeID", bnode}
  end

  defp description_id(%IRI{} = iri, base, fun, description) when is_function(fun) do
    description_id(iri, base, fun.(description), description)
  end

  defp description_id(%IRI{} = iri, base, true, _) do
    case attr_val_uri(iri, base) do
      "#" <> value -> {"rdf:ID", value}
      value -> {"rdf:about", value}
    end
  end

  defp description_id(%IRI{} = iri, base, false, _) do
    {"rdf:about", attr_val_uri(iri, base)}
  end

  defp predications(description, base, property_name) do
    flat_map_while_ok(description.predications, fn {property, objects} ->
      with {:ok, {name, declarations}} <- property_name.(property) do
        {:ok, objects |> Map.keys() |> Enum.map(&statement(name, declarations, &1, base))}
      end
    end)
  end

  defp statement(name, declarations, %IRI{} = iri, base) do
    element(name, declarations ++ [{"rdf:resource", attr_val_uri(iri, base)}], [])
  end

  defp statement(name, declarations, %BlankNode{value: value}, _base) do
    element(name, declarations ++ [{"rdf:nodeID", value}], [])
  end

  @xml_literal IRI.to_string(RDF.XMLLiteral)

  defp statement(name, declarations, %Literal{literal: %{datatype: @xml_literal}} = literal, _) do
    element(name, declarations ++ [{"rdf:parseType", "Literal"}], Literal.lexical(literal))
  end

  defp statement(name, declarations, %Literal{} = literal, base) do
    element(
      name,
      declarations ++ literal_attributes(literal, base),
      [{:characters, Literal.lexical(literal)}]
    )
  end

  defp literal_attributes(%Literal{literal: %LangString{language: language}}, _),
    do: [{"xml:lang", language}]

  defp literal_attributes(%Literal{literal: %XSD.String{}}, _), do: []

  defp literal_attributes(%Literal{literal: %datatype{}}, base),
    do: [{"rdf:datatype", datatype.id() |> attr_val_uri(base)}]

  defp literal_attributes(_, _), do: []

  defp attr_val_uri(iri, nil), do: iri
  defp attr_val_uri(%IRI{value: uri}, base), do: attr_val_uri(uri, base)

  defp attr_val_uri(iri, base) do
    String.replace_prefix(iri, base, "")
  end

  # A prefix doesn't fit, if what it leaves of the IRI is not usable as the name of an element.
  defp qname(%IRI{value: iri}, prefixes) do
    Enum.find_value(prefixes, fn {prefix, namespace} ->
      namespace = to_string(namespace)
      local_name = String.replace_prefix(iri, namespace, "")

      if local_name != iri and NCName.valid?(local_name) do
        if prefix in [nil, :""], do: local_name, else: "#{prefix}:#{local_name}"
      end
    end)
  end
end
