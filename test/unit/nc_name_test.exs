defmodule RDF.XML.NCNameTest do
  use ExUnit.Case, async: true

  alias RDF.XML.NCName

  test "valid?/1" do
    for name <- ["a", "Z", "_", "_1", "a1", "a.b-c", "größe", "äx", "名前", "a·b", "𐀀"] do
      assert NCName.valid?(name)
    end

    for name <- [
          "",
          "1",
          "1a",
          "-a",
          ".a",
          "·a",
          "a b",
          "a:b",
          ":a",
          "a/b",
          "a×b",
          "a%20b",
          "a\xFF"
        ] do
      refute NCName.valid?(name)
    end
  end

  test "split/1" do
    for {iri, split} <- [
          {"http://example.com/p", {"http://example.com/", "p"}},
          {"http://example.com/a#b.c-1", {"http://example.com/a#", "b.c-1"}},
          {"http://example.com/123abc1", {"http://example.com/123", "abc1"}},
          {"http://example.com/-a", {"http://example.com/-", "a"}},
          {"http://example.com/größe", {"http://example.com/", "größe"}},
          {"http://example.com/a×b", {"http://example.com/a×", "b"}},
          {"urn:isbn:0x", {"urn:isbn:0", "x"}},
          {"mailto:a@b", {"mailto:a@", "b"}},
          {"http://example.com/", nil},
          {"http://example.com/123", nil},
          {"http://example.com/a/1-2", nil},
          {"name", nil},
          {"", nil}
        ] do
      assert NCName.split(iri) == split
    end
  end
end
