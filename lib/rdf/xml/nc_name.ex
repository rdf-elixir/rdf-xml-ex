defmodule RDF.XML.NCName do
  @moduledoc !"""
             The names without a colon of XML, of which qualified names consist.

             see https://www.w3.org/TR/xml-names/#NT-NCName
             """

  # NameStartChar of https://www.w3.org/TR/xml/#NT-Name without the colon
  defguardp is_start_char(char)
            when char in ?a..?z or char in ?A..?Z or char == ?_ or
                   char in 0xC0..0xD6 or char in 0xD8..0xF6 or char in 0xF8..0x2FF or
                   char in 0x370..0x37D or char in 0x37F..0x1FFF or char in 0x200C..0x200D or
                   char in 0x2070..0x218F or char in 0x2C00..0x2FEF or char in 0x3001..0xD7FF or
                   char in 0xF900..0xFDCF or char in 0xFDF0..0xFFFD or char in 0x10000..0xEFFFF

  # NameChar of https://www.w3.org/TR/xml/#NT-Name without the colon
  defguardp is_name_char(char)
            when is_start_char(char) or char in ?0..?9 or char in [?-, ?., 0xB7] or
                   char in 0x300..0x36F or char in 0x203F..0x2040

  @doc """
  Checks if the given string is an NCName.
  """
  @spec valid?(String.t()) :: boolean
  def valid?(<<char::utf8, rest::binary>>) when is_start_char(char), do: name_chars?(rest)
  def valid?(_), do: false

  defp name_chars?(<<char::utf8, rest::binary>>) when is_name_char(char), do: name_chars?(rest)
  defp name_chars?(rest), do: rest == ""

  @doc """
  Splits an IRI into a namespace and the longest NCName at its end.

  Returns `nil` if there is no such split.
  """
  @spec split(String.t()) :: {namespace :: String.t(), local_name :: String.t()} | nil
  def split(iri) do
    case local_name(iri, nil) do
      local_name when local_name in [nil, iri] -> nil
      local_name -> {binary_part(iri, 0, byte_size(iri) - byte_size(local_name)), local_name}
    end
  end

  # The second argument is what follows the last character which can't be part of a name,
  # from the first character on which can start one.
  defp local_name(<<char::utf8, rest::binary>> = name, nil) when is_start_char(char),
    do: local_name(rest, name)

  defp local_name(<<char::utf8, rest::binary>>, name) when is_name_char(char),
    do: local_name(rest, name)

  defp local_name(<<_, rest::binary>>, _), do: local_name(rest, nil)
  defp local_name("", name), do: name
end
