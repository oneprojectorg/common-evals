# Common Evals

A configuration-first collection of evaluations for LLM tasks related to
[Common](https://github.com/oneprojectorg/common/), One Project's platform for
participatory decision-making. Evaluations are configured in Promptfoo YAML.
Most of the code is small TypeScript scripts: they fetch real datasets and
turn them into test cases, export scores for the rubric spreadsheet, and save
runs for the results site, which Pelican builds.

On Common, an organization runs a decision process: members submit proposals,
reviewers shortlist them, members vote, and the winners are funded or adopted.
A proposal has a title and summary and may carry a budget, a location, and a
category from a list the decision's admins define. Admins merge duplicate
proposals, and the merge note goes to the authors of the merged-away proposal.
The evaluation cases model those tasks: summarizing a proposal for its card,
classifying it into the decision's categories, and deciding whether two
proposals should be merged.

## Setup

Requires [Node.js](https://nodejs.org/) 22.18 or later and
[just](https://github.com/casey/just), plus llama-server for the local model and
pandoc for the deck. On a Mac with [Homebrew](https://brew.sh/), the
[`Brewfile`](Brewfile) installs all of them and one recipe does the rest:

```sh
brew bundle install
just install       # brew bundle install, then npm install
just validate      # check the configuration without model calls
```

Promptfoo runs through `npx`, so `npm install` only covers the dataset scripts.

## Run evaluations

API keys can live in `.env.local` at the repository root: copy
[`.env.example`](.env.example) and fill in the keys you have. Every `just`
recipe loads the file, so the `export` lines below are only needed when a key
is not in it. A key exported in the shell wins over the file, which keeps
one-off overrides working.

Each `just` recipe selects one target provider. Every API-backed recipe grades
with one fixed judge — GLM-5.3 on Hugging Face's router, set by the `grader`
variable at the top of the [`justfile`](justfile) — so rubric scores are
comparable across models: a score difference means the model differed, not the
judge. All of these recipes therefore need `HF_TOKEN` in addition to the
tested provider's key. An open-model judge keeps grading independent of the
lab APIs under comparison; the trade-off is that GLM judges its own answers in
the GLM rows, so prefer the exact-match columns there.

The variable can also be overridden for one run. For example, grade with
Claude Opus 5.5, which needs `ANTHROPIC_API_KEY` instead of
`HF_TOKEN`:

```sh
just grader=anthropic:messages:claude-opus-5-5 eval-matrix
```

A Claude judge mirrors the GLM caveat: the two Claude rows are then judged by
the grader itself or a sibling model, so prefer the exact-match columns for
those rows instead.

The default recipe runs Claude Sonnet 5.5:

```sh
export ANTHROPIC_API_KEY=...
just eval
just view          # open the latest results in Promptfoo's web viewer
```

Sonnet 5.5 runs at high effort by default, which is more thinking than a
short classification or merge case needs. To spend less on a large run, add an
effort setting to the provider entry in `promptfooconfig.yaml`:

```yaml
  - id: anthropic:messages:claude-sonnet-5-5
    label: Anthropic Claude Sonnet 5.5
    config:
      effort: low
```

Run Claude Opus 5.5, the frontier anchor for the model comparison:

```sh
just eval-opus
```

Run OpenAI's GPT-6 Luna using `OPENAI_API_KEY`:

```sh
export OPENAI_API_KEY=...
just eval-openai
```

Run Google's Gemini 3.6 Flash using `GOOGLE_API_KEY` (the Pro tier is still
preview-only; its id is noted in the config):

```sh
export GOOGLE_API_KEY=...
just eval-gemini
```

Run a local model with
[llama-server](https://github.com/ggml-org/llama.cpp/tree/master/examples/server).
The recipe below serves [Apertus 1.5 8B](https://huggingface.co/swiss-ai/Apertus-v1.5-8B)
as a community text-only GGUF conversion, since the official checkpoint is
multimodal and only runs under vLLM or Transformers. The first run downloads
about 8.5 GB. Leave it running in its own terminal:

```sh
just serve-apertus
```

Any other GGUF works the same way if it is served on port `8080` with the alias
`local-model`:

```sh
llama-server -m /path/to/model.gguf --alias local-model --port 8080
```

Then run the local eval:

```sh
just eval-local
```

Run the open models on Together AI using `TOGETHER_API_KEY`:

```sh
export TOGETHER_API_KEY=...
just eval-glm          # GLM-5.3
just eval-glm-flash    # GLM-5.3 Flash
just eval-deepseek     # DeepSeek V4 Pro
just eval-kimi         # Kimi K3
just eval-inkling-2-small  # Inkling 2 Small (Thinking Machines)
```

There is no Together AI Qwen row: Together's current Qwens are either
dedicated-endpoint-only (the 2.4T flagship, the 3.5 line) or streaming-only
(3.8 Flash, the 3.6 and 3.7 Plus tiers), and Promptfoo can call neither. The
Qwen rows run through Hugging Face's router below.

DeepSeek has no multimodal support. That does not affect this suite — every
case is text-only — but it matters if Common later needs image input, so it
stays on the record here.

GLM-5.3 and the Qwens also run through Hugging Face's
[inference router](https://huggingface.co/docs/inference-providers/index),
using `HF_TOKEN`. GLM-5.3 is the same checkpoint as on Together AI, so a
difference between its Together row and its Hugging Face row reflects the
hosting (quantization, serving stack), not the model:

```sh
export HF_TOKEN=...
just eval-hf-glm       # GLM-5.3 on Hugging Face, graded by GLM-5.3 itself
just eval-hf-qwen      # Qwen3.8 2.4T on Hugging Face
just eval-hf-qwen-27b  # Qwen3.8 27B
just eval-hf-qwen36    # Qwen3.6 35B A3B
just eval-hf-apertus   # Apertus v1.5 70B
just eval-hf-inkling   # Inkling 2 Small, graded by GLM-5.3 on the router
just eval-hf-inkling-mini  # Inkling 2 Mini
just eval-hf-inkling-full  # Inkling, the full model (Modal is its only route)
just eval-hf-kimi      # Kimi K3
just eval-hf-mistral   # Mistral Large 4
just eval-hf-mistral5  # Mistral 5 Flash (preview)
```


Apertus v1.5 70B, the Swiss AI Initiative's open model, runs only through the
router — Together AI does not host the Apertus family. It is the hosted
sibling of the 8B model the local recipes serve with llama-server. On
2026-12-17 no router provider served it, so `eval-hf-apertus` fails with
`400 model_not_supported` until one returns. Mistral
Large 4 is router-only too, served through Mistral's own route.

`eval-hf-glm` pins its grader to the Hugging Face-served GLM-5.3, which is now
also the default grader, so it runs on `HF_TOKEN` alone. It self-grades: its
rubric scores reflect GLM's agreement with its own answers and are not
comparable with the other recipes' scores. The same caveat applies to the
Hugging Face GLM-5.3 row of any matrix run under the default grader. Use the
exact-match columns for those rows.

The other exceptions to the fixed grader are `eval-generated`, whose default
model (`hf-glm-5.3`) self-grades exactly like `eval-hf-glm`, and the local runs
(`eval-local` and `just eval-generated local`), where llama-server grades its
own answers so no paid API is needed; treat the local rubric scores as a smoke
test. The exact-match checks on
classification labels and merge decisions never depend on the grader.

## Compare models

`eval-matrix` runs the comparison providers — both Claude tiers, GPT-6 Luna,
Gemini 3.6 Flash, and the Together AI open models — over the same cases in one
run and writes `results/matrix.json`. The grader's key is required
(`HF_TOKEN` by default). Every provider key is optional: the recipe
skips any model whose key (`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`,
`GOOGLE_API_KEY`, `TOGETHER_API_KEY`, `HF_TOKEN`) is not set and says so:

```sh
just eval-matrix
just view             # inspect the side-by-side results
just scores           # model x task CSV rows for the rubric spreadsheet
```

The matrix runs the hand-written starter cases by default. `eval-all` runs
everything — the starter cases plus the cases built from the catalog datasets
(Cambridge PB, LA Fires, state employees) — rebuilding the generated cases
first:

```sh
just eval-all
```

To run only the dataset cases, point the `config` variable at the generated
config:

```sh
just build-cases
just config=promptfooconfig.generated.yaml eval-matrix
```

`just scores` runs [`scripts/export-scores.ts`](scripts/export-scores.ts),
which aggregates `results/matrix.json` into one CSV row per model per task
(cases, passes, pass rate, mean score) plus an `all` row per model, shaped for
pasting into the Category Scores tab of the rubric spreadsheet. Raw results
under `results/` are git-ignored; `just publish` commits a slim copy under
`runs/` instead (see [Publish results](#publish-results)).

One caveat on the scores: with the default grader GLM-5.3 judges the matrix,
so the GLM rows are judged by themselves or a sibling model; prefer the
exact-match columns when comparing those rows against the rest. The same
applies to the Claude rows when a Claude model is the grader.

## What a run costs

A run makes one model call per provider per case, plus one grader call per
`llm-rubric` assertion per result. Our cases carry two rubric assertions (the
shared `defaultTest` rubric and the per-case one), so each case costs one
target call and two grader calls per model. Promptfoo prints the token totals,
split into provider and grading, at the end of every run. Promptfoo also
caches responses, so a re-run only pays for what changed.

Every hosted provider entry in `promptfooconfig.yaml` carries its price as
`inputCost` and `outputCost` (dollars per token), so Promptfoo records a
dollar cost on each result. Promptfoo never prints the total, so `eval-matrix`
ends by running [`scripts/report-costs.ts`](scripts/report-costs.ts), which
prints provider cost, grading cost, and the sum, per model and in total. Run
it again any time with `just costs`. Update the prices in the config when the
providers change theirs.

Measured on the generated cases (November 2026): a target call averages about
320 prompt and 260 completion tokens; a grader call about 460 and 350.
Reasoning models (Kimi, DeepSeek) bill their thinking as completion tokens.
Model prices per million tokens (in/out) ranged from $0.15/$0.50 (GLM-5.3
Flash) to $3/$15 (Kimi K3). At those prices, one case across the nine
Together and Hugging Face models costs about $0.014 in target calls and
$0.039 in grading: roughly five cents per case. That puts `just eval-all`
(61 cases) near $3.20, the dataset cases alone near $2.60, the starter cases
alone near $0.60, and a single-model recipe such as `just eval-glm` near
$0.07.

Grading is about three quarters of the bill, because every result gets two
GLM-5.3 rubric calls. To cut it by about 90%, grade with the Flash tier:

```sh
just grader=huggingface:chat:zai-org/GLM-5.3-Flash eval-all
```

The trade-off is a weaker judge; the exact-match columns are unaffected.
Summarization and merge cases run longer than classification, and prices
drift, so treat these numbers as the shape of the bill rather than the bill.

Provider endpoints and model IDs live in
[`promptfooconfig.yaml`](promptfooconfig.yaml). Edit those entries to change
the local alias, llama-server URL, or any hosted model id. See
Promptfoo's [OpenAI-compatible provider docs](https://www.promptfoo.dev/docs/providers/openai/),
[Together AI provider docs](https://www.promptfoo.dev/docs/providers/togetherai/),
[Anthropic provider docs](https://www.promptfoo.dev/docs/providers/anthropic/),
and [Google provider docs](https://www.promptfoo.dev/docs/providers/google/)
for details.

## Publish results

The results site at <https://oneprojectorg.github.io/common-evals/> shows
every published run: a model x task matrix of pass rates, mean scores,
latency, and cost, and each case with every model's output and the grader's
reasons. [Pelican](https://getpelican.com/) builds it from the runs committed
under [`runs/`](runs/). Its settings, theme, and the plugin that reads the
runs are in [`site/`](site/), and pipenv manages its Python dependencies
([`site/Pipfile`](site/Pipfile)).

`publish` runs a fixed set of models, saves the run, and then commits and
pushes the run directory. It commits only that directory, so other work in
the tree stays out of the commit. The set is the `publish_models` variable at
the top of the [`justfile`](justfile):

| Model | Provider |
| --- | --- |
| Claude Opus 5.5 | Anthropic |
| Claude Sonnet 5.5 | Anthropic |
| Kimi K3 | Hugging Face's router |
| GLM-5.3 Flash | Hugging Face's router |
| Mistral Large 4 | Hugging Face's router |
| Inkling (Thinking Machines) | Hugging Face's router |
| Inkling 2 Small | Hugging Face's router |
| Inkling 2 Mini | Hugging Face's router |

Apertus v1.5 70B is out of the set: no router provider served it on
2026-12-17. The set needs `ANTHROPIC_API_KEY` and `HF_TOKEN`. When a key is missing,
`publish` stops before it runs any model, so a run never publishes only part
of the set. A failing case does not stop `publish`; it is part of the run.
The default grader is GLM-5.3, so the GLM-5.3 Flash row is judged by its
larger sibling: prefer the exact-match checks when you compare that row.
`publish` accepts the same `config` and `grader` variables as the matrix:

```sh
just publish                                                  # starter cases
just config=promptfooconfig.generated.yaml publish --name generated
just publish-all                                              # every suite, like eval-all
just publish_models="claude-opus-5-5|DeepSeek-V4" publish    # another set
```

[`scripts/save-run.ts`](scripts/save-run.ts) writes `runs/<id>/run.json` and
`runs/<id>/scores.csv`. The id is the eval's start time in UTC. `run.json`
holds the per-model scores and costs, each case's outputs, and the grader's
reasons. It leaves out the raw Promptfoo file, which carries HTTP headers and
local paths. When the grader gives no usable verdict on every check a result
failed ("No output", an echoed reply format, or unparseable JSON), the site
and `scores.csv` count that result as not graded, apart from the pass rate.
To publish an earlier `results/matrix.json` without a new eval,
run `just save-run` and commit the directory it prints.

A push to `main` that changes `runs/` or `site/` starts
[`.github/workflows/pages.yml`](.github/workflows/pages.yml). The workflow
builds the site and deploys it to GitHub Pages. A run pushed from a branch
goes live when the branch merges. To preview the site locally:

```sh
just site-serve    # http://localhost:8000, rebuilds on change
```

The repository's Pages source must be GitHub Actions (Settings → Pages →
Build and deployment → Source).

## Hand-written cases

[`promptfooconfig.yaml`](promptfooconfig.yaml) follows Promptfoo's
[configuration guide](https://www.promptfoo.dev/docs/configuration/guide/):
the prompt template lives in [`prompts/`](prompts/), each task's test cases
live in their own YAML file under [`tests/`](tests/), and `defaultTest` holds
the category list and grounding rubric shared by every case.

- [`tests/summarization.yaml`](tests/summarization.yaml): proposal-card
  summaries, the primary use case — a straightforward card, a proposal with
  no budget (the summary must not invent one), a rambling proposal to
  condense, and an arts case. Every case also has a hard word-count check.
- [`tests/classification.yaml`](tests/classification.yaml): one case per
  category of an example neighborhood improvement fund.
- [`tests/merge.yaml`](tests/merge.yaml): merge outcomes for duplicate,
  related-but-distinct, and vague proposal pairs.

The proposals in these files are invented examples in the style of a
participatory budgeting decision. Categories on Common are defined per
decision, so each case passes the decision's category list in the input rather
than assuming a global taxonomy. Classification labels and merge decisions have
direct output checks; rubrics also assess rationale and grounding.

To add a task, create a new file under `tests/` and list it under `tests:` in
the main config.

## Real datasets

[`data/catalog.yaml`](data/catalog.yaml) lists 19 public participatory
budgeting and civic-input datasets with resident proposals, the staff or AI
summaries and labels made from them, and the decisions that followed.
[`data/readme.md`](data/readme.md) explains the catalog fields, which datasets
answer which question, licenses, and how author names are handled.

```sh
just catalog                       # list datasets, access status, file counts
just download cambridge-pb         # fetch one or more ids into data/raw/<id>/
just download-all                  # every public dataset, about 600 MB
just build-cases                   # write tests/generated/*.yaml from the data
just eval-generated                # run the generated cases on HF GLM-5.3 (HF_TOKEN)
just eval-generated local          # the same cases on llama-server, self-graded
just eval-generated sonnet deepseek kimi   # several models in one run, fixed grader
just eval-generated hf-inkling     # Inkling 2 Small on Hugging Face's router (HF_TOKEN)
just eval-generated inkling        # Inkling 2 Small on Together AI (TOGETHER_API_KEY)
just config=promptfooconfig.generated.yaml eval-matrix   # on the hosted models
```

`build-cases` samples a fixed number of rows per label with a seed, so the same
seed reproduces the same cases, and it never copies an author name into a case.
It also writes `promptfooconfig.generated.yaml`, a copy of the main config whose
tests are the generated files, because Promptfoo merges the prompts of two
configs passed together and runs every case twice. The copy snapshots the main
config's providers, so re-run `just build-cases` after changing them. Downloads, generated cases,
and the generated config are ignored by git.

The scripts under [`scripts/`](scripts/) are TypeScript and run directly on
Node without a build step. Run `npm run typecheck` after editing them.

## Presentation

[`presentations/common-evals.md`](presentations/common-evals.md) is a short
deck on how this repository works, in the format of the decks in
`oneproject-knowledge-base/presentations/`. One `#` heading is one slide and
`::: handout` blocks are speaker notes. Build it with
[pandoc](https://pandoc.org/) into a single offline HTML file:

```sh
just build-presentation presentations/common-evals.md
open presentations/common-evals.html
```

The theme in `templates/ef-cherie-slidy.css` is a copy of the knowledge base
theme, and `templates/slidy/` holds the W3C Slidy script, stylesheet, and icons
so the build needs no network access.

## Open questions

- Which Common use cases should we prioritize? Summaries, categorization, and
  merge suggestions are starting points; drafting the merge note sent to
  merged-away authors and review rubric scoring are candidates.
- Which real decisions should ground the cases? Cambridge committees,
  Engaged California topics, and the state-employee idea extractions are the
  first builders; Columbus data on Common is the target once it can be exported
  anonymized.
- What criteria should govern whether proposals are merged? Common records a
  merge as an admin action with a note, and does not define the criteria.
  Toulouse and Barcelona list related proposals and could supply merge cases.
- Which metrics best assess quality? Consider combining task-specific checks
  with similarity measures such as BERTScore or ROUGE; similarity alone may not
  measure correctness, tone, or usefulness.
