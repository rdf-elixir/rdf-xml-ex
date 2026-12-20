# Benchmarks

[Benchee](https://github.com/bencheeorg/benchee)-based benchmark suites, organized
by area. They are a manual tool for guiding and guarding performance work — there
is deliberately no CI gating, since shared runners are far too noisy for it.

The suites measure what is specific to RDF/XML, above all the difference between
reading and writing files with and without a stream, on which the `:streaming`
declarations of the decoder and the encoder are based.

## The harness is the one of RDF.ex

The implementation of `mix bench`, the shared Benchee configuration, the generators
and the report formatter are not copied into this repository. `bench/support/setup.exs`
loads them from `bench/support` of the `rdf` dependency, so the benchmarks need a
checkout of [RDF.ex](https://github.com/rdf-elixir/rdf-ex) as that dependency:

```sh
RDF_EX_PACKAGES_SRC=LOCAL mix bench    # takes RDF.ex from ../rdf
```

Where the dependency comes from Hex, `RDF_BENCH_SUPPORT` names the `bench/support`
directory of a checkout instead.

What the harness offers is described in `bench/README.md` of RDF.ex and applies here
unchanged: the sizes (`BENCH_SIZES`), the quick pass (`BENCH_WARMUP`, `BENCH_TIME`),
the baselines and comparisons (`BENCH_SAVE`, `BENCH_LOAD`), the results per machine
under `bench/results/` and how to read the numbers.

## Running

```sh
mix bench                          # list the available areas and suites
mix bench serialization            # run every suite of an area
mix bench serialization/encode     # run a single suite
mix run bench/serialization/encode.exs
```

Benchmarks run in `MIX_ENV=dev`. A full `mix bench serialization` takes less than ten
minutes at the shared `warmup: 1 / time: 3` configuration.

## Re-measuring a baseline in an older checkout

Copy `bench/` over the old checkout. Its `mix.exs` doesn't carry the alias and its
`rdf` dependency doesn't carry the harness, so name both:

```sh
RDF_BENCH_SUPPORT=../rdf/bench/support \
  BENCH_SAVE=baseline mix run ../rdf/bench/support/run.exs serialization
```

## Layout

```
bench/
├── support/setup.exs   loads the harness of RDF.ex
├── serialization/      the suites
├── results/            per-machine subtrees; git-ignored
└── local/              ad-hoc benchmarks; git-ignored, runnable (`mix bench local/foo`), not listed
```

The scripts directly under `bench/` and the document in `bench/data/` are older and
independent of the harness; run them with `mix run bench/decoder.exs` and
`mix run bench/encoder.exs`.
