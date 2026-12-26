defmodule RDF.XML.Decoder do
  @base_type [
    type: {:or, [:string, {:struct, RDF.IRI}, {:struct, URI}, nil]},
    type_doc: "`t:String.t/0` | `t:RDF.IRI.t/0` | `t:URI.t/0`"
  ]

  @options [
    base:
      @base_type ++
        [
          doc: """
          Allows to specify the base URI to be used in contexts where relative URIs are
          used and no base URI is defined with a `xml:base` definition.
          The default is `RDF.default_base_iri/0`.
          """
        ],
    base_iri: @base_type ++ [doc: "An alias for `:base`."],
    bnode_prefix: [
      type: {:or, [:string, nil]},
      type_doc: "`t:String.t/0`",
      doc: """
      Allows to specify the prefix which auto-generated blank nodes should get.
      The default is `"b"`.
      """
    ]
  ]

  @moduledoc """
  A decoder for RDF/XML serializations to `RDF.Graph`s.

  As for all decoders of `RDF.Serialization.Format`s, you normally won't use these
  functions directly, but via one of the `read_` functions on the `RDF.XML` format
  module or the generic `RDF.Serialization` module.


  ## Options

  #{NimbleOptions.docs(@options)}
  """

  # Streaming is preferred, since most files are read faster with it and with a lower memory peak.
  use RDF.Serialization.Decoder, streaming: :preferred, options: @options

  alias RDF.XML.Decoder.{Grammar, EventHandler}
  alias RDF.Graph
  alias RDF.Serialization.ParseError

  @core_syntax_terms ~w[rdf:RDF rdf:ID rdf:about rdf:parseType rdf:resource rdf:nodeID rdf:datatype]
  @old_terms ~w[rdf:aboutEach rdf:aboutEachPrefix rdf:bagID]

  @doc false
  def core_syntax_terms, do: @core_syntax_terms

  @doc false
  def old_terms, do: @old_terms

  @doc """
  Decodes an RDF/XML string to a `RDF.Graph`.

  The result is returned in an `:ok` tuple or an `:error` tuple in case of an error.
  The `line` of an `RDF.Serialization.ParseError` is the one the parser had reached,
  e.g. the last line of a tag which extends over several lines.

  For a description of the available options see the [module documentation](`RDF.XML.Decoder`).
  """
  @impl RDF.Serialization.Decoder
  @spec decode(String.t(), keyword) :: {:ok, Graph.t()} | {:error, Exception.t()}
  def decode(string, opts \\ []), do: do_decode(&parse_string/2, string, opts)

  @doc """
  Decodes an RDF/XML stream to a `RDF.Graph`.

  The `line` of an `RDF.Serialization.ParseError` is the number of the element
  of the stream.

  For a description of the available options see the [module documentation](`RDF.XML.Decoder`).
  """
  @impl RDF.Serialization.Decoder
  @spec decode_from_stream(Enumerable.t(), keyword) :: {:ok, Graph.t()} | {:error, Exception.t()}
  def decode_from_stream(stream, opts \\ []), do: do_decode(&parse_stream/2, stream, opts)

  defp do_decode(parse_fun, input, opts) do
    with {:ok, initial_state} <- Grammar.initial_state(opts),
         {:ok, {_, graph, _, _}} <- parse_fun.(input, initial_state) do
      {:ok, graph}
    else
      {:error, error} -> {:error, parse_error(error, nil)}
      {:error, error, line} -> {:error, parse_error(error, line)}
    end
  rescue
    # The check of rdf:ID values is not strict enough to reject all which don't result in an IRI.
    error in RDF.IRI.InvalidError ->
      {:error, parse_error(error, nil)}

    # Saxy has no clause for the end of the input and for invalid UTF-8 within a comment or a
    # processing instruction before the root element (https://github.com/qcam/saxy/issues/150).
    # Only an error which its parser raised itself is answered: the event handler runs in
    # modules of its own, so that an error of the grammar is still raised.
    error in CaseClauseError ->
      case __STACKTRACE__ do
        [{parser, _, _, _} | _] when parser in [Saxy.Parser.Binary, Saxy.Parser.Stream] ->
          description =
            "unexpected end of input or invalid UTF-8 in a comment or processing instruction " <>
              "before the root element"

          {:error, parse_error(%ParseError{description: description}, nil)}

        stacktrace ->
          reraise error, stacktrace
      end
  end

  defp parse_string(string, initial_state) do
    case Saxy.parse_string(string, EventHandler, initial_state) do
      {:ok, state} ->
        {:ok, state}

      {:halt, {:error, error}, rest} ->
        {:error, error, line(string, byte_size(string) - byte_size(rest))}

      {:error, error} ->
        {:error, error, line(string, error.position)}
    end
  end

  # A line break at the very end of the document doesn't start another line, so that the end
  # of the document is on the same line as for a stream of its lines.
  defp line(string, position) do
    position = min(position, max(byte_size(string) - 1, 0))
    length(:binary.matches(string, "\n", scope: {0, position})) + 1
  end

  # Not with Saxy.parse_stream/3, since it doesn't tell in which element of the stream an error is.
  defp parse_stream(stream, initial_state) do
    {:ok, partial} = Saxy.Partial.new(EventHandler, initial_state)

    stream
    |> Enum.reduce_while({partial, 0}, fn element, {partial, count} ->
      case Saxy.Partial.parse(partial, element) do
        {:cont, partial} -> {:cont, {partial, count + 1}}
        {:halt, {:error, error}, _} -> {:halt, {:error, error, count + 1}}
        {:error, error} -> {:halt, {:error, error, count + 1}}
      end
    end)
    |> case do
      {:error, _, _} = error ->
        error

      {partial, count} ->
        with {:error, error} <- Saxy.Partial.terminate(partial),
             do: {:error, error, max(count, 1)}
    end
  end

  defp parse_error(%ParseError{} = error, line), do: %{error | format: RDF.XML, line: line}

  defp parse_error(error, line),
    do: %ParseError{format: RDF.XML, line: line, description: Exception.message(error)}
end
