# Loads the benchmark harness, which is the one of RDF.ex and not copied into this project.
#
# It is taken from `bench/support` of the `rdf` dependency, where it is when the dependency
# is a checkout of RDF.ex (`RDF_EX_PACKAGES_SRC=LOCAL`). `RDF_BENCH_SUPPORT` names another
# directory, e.g. to measure an older checkout, whose dependency comes from Hex.

support =
  case System.get_env("RDF_BENCH_SUPPORT") do
    empty when empty in [nil, ""] -> Path.join(Mix.Project.deps_paths()[:rdf], "bench/support")
    dir -> dir
  end

unless File.regular?(Path.join(support, "setup.exs")) do
  Mix.raise("""
  no benchmark harness at #{support}

  The benchmarks use the harness of RDF.ex. Run them with a checkout of RDF.ex as the
  rdf dependency (RDF_EX_PACKAGES_SRC=LOCAL), or set RDF_BENCH_SUPPORT to the
  bench/support directory of such a checkout.
  """)
end

Code.require_file(Path.join(support, "cli.ex"))
Code.require_file(Path.join(support, "setup.exs"))
