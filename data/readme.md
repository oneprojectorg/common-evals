# Dataset catalog

`catalog.yaml` lists the participatory budgeting (PB) and civic-input datasets
we can use to ground evaluations in real proposals. The list comes from the
dataset review of 2026-10-08 and was re-checked against the live sources on
2026-10-20. `scripts/download.ts` reads the catalog and saves files under
`data/raw/<id>/`, which git ignores.

## How it works

The pipeline has three stages:

1. **Catalog.** Each entry in `catalog.yaml` records where a dataset's files
   live, whether a script may fetch them (`access`), what residents wrote
   (`resident_text`), and what that text was reduced to and by whom
   (`compressed`). That last pair is the point: the resident text can serve
   as a case input, and the staff or AI compression as its expected output.
2. **Download.** `just download <id>` fetches the public files into
   `data/raw/<id>/` and writes a manifest with the size, hash, and fetch time
   of each file. Datasets a script cannot fetch are skipped with a note that
   says what a person must do.
3. **Build.** `just build-cases` samples rows from the downloaded files into
   Promptfoo cases under `tests/generated/`: the resident text becomes
   `{{input}}`, and the dataset's label or reference summary becomes the
   check. Sampling is seeded, so the same seed yields the same cases.

The rest of this file covers each stage in detail.

## Download

Install the script dependencies once, then download by catalog id:

```sh
npm install
just catalog                      # list ids, access status, file counts
just download cambridge-pb        # one or more ids
just download-all                 # every public dataset, about 600 MB
```

Each dataset folder receives a `manifest.json` with the URL, byte count,
SHA-256, and fetch time of every file. Archives are extracted into the same
folder. A second run skips files that exist. Add `--force` to fetch again.

Three access values need a person:

- `blocked`: Barcelona and Helsinki answer scripts with an nginx 403. Open the
  homepage in a browser, click Download, and save the zip under the path the
  access note gives. Unzip it there.
- `request`: Aarau and the large U.S. cities have no export. Ask the publisher.
- `internal`: Columbus runs on Common. Export anonymized proposals through the
  service layer.

The script fetches with GET only. Decidim exports redirect to presigned
object-storage URLs, and those URLs reject HEAD.

## Catalog fields

| Field | Meaning |
| --- | --- |
| `id` | Folder name under `data/raw/` and the argument to `just download` |
| `access` | `public`, `blocked`, `internal`, `request`, or `unreleased` |
| `resident_text` | The free text residents wrote, if the files contain any |
| `compressed` | The shorter form that text was reduced to, and who wrote it |
| `chain` | The stages a submission can be traced through |
| `names_present` | `true` when author names are in the files |
| `license` | The stated terms. "none stated" means we found none |
| `eval_uses` | Common tasks the data can ground: summarization, classification, merge, screening |
| `files` | `name` is the local file name, `url` the download, `unzip: true` extracts the archive |

## Which datasets answer which question

Six datasets hold both resident text and a traceable chain: the two Engaged
California consultations, Cambridge, Barcelona, Toulouse, and Helsinki. Only
Engaged California and Habermas Machine contain machine compression. Every
other chain was compressed by staff.

| Need | Use |
| --- | --- |
| Summarization with a reference | `engaged-ca-state-employees`: each `IDEA_TEXT` was extracted from one `COMMENT` |
| Classification with a real label set | `cambridge-pb` (`Committee`), `engaged-ca-la-fires` (`TOPIC`), `somerville-pb` (`Category`, `Theme`) |
| Screening decisions with reasons | `cambridge-pb` (`Project Status`), `toulouse-decidim` (`state`, `answer/fr`) |
| Merge candidates | `toulouse-decidim` and `barcelona-decidim` list related proposals |
| Ballots and winners only | `pabulib`, `stanford-pb-preferences`, `nyc-pb`, `paris-budget-participatif` |

## Names and licenses

Cambridge, Barcelona, Toulouse, and Helsinki include author names. The case
builder never copies a name into a test case. Strip the name columns before
any other use.

Helsinki text is CC BY-NC-SA and Barcelona is CC BY-SA. Both are fine for
research. Check them before derived data feeds a commercial product. The
Engaged California files state no license; confirmation from the California
Office of Data and Innovation is pending.

## Build test cases

`scripts/build-cases.ts` turns downloaded data into Promptfoo test files under
`tests/generated/`, which git ignores:

```sh
just build-cases                  # every builder whose data is present
just build-cases --per-label 3 --seed 7 cambridge-classification
just eval-generated               # run the generated cases on HF GLM-5.3
```

`build-cases` also writes `promptfooconfig.generated.yaml`, a copy of the main
config whose tests are the generated files. Promptfoo merges the prompts of
two configs passed together and runs every case twice, so the generated cases
get a config of their own. `eval-generated` runs GLM-5.3 on Hugging Face's
router by default (`HF_TOKEN`, self-graded) and accepts model names, for
example `just eval-generated sonnet deepseek`; `just eval-generated local`
uses llama-server for both target and grader, so start it with
`just serve-apertus` first. Pass the config to any other `promptfoo eval`
command with `-c`.

| Builder | Dataset | Task | Check |
| --- | --- | --- | --- |
| `cambridge-classification` | `cambridge-pb` | Pick the committee for an idea from the latest cycle | `contains` the committee, plus a rubric |
| `la-fires-classification` | `engaged-ca-la-fires` | Pick the AI-assigned topic for a comment | `contains` the topic, plus a rubric |
| `state-employees-summarization` | `engaged-ca-state-employees` | State the idea in a comment | Rubric against the published `IDEA_TEXT` |

### How a row becomes a case

Every case fills the same `{{task}}`, `{{input}}`, and (for classification)
`{{categories}}` variables as the hand-written tests, so
`prompts/proposal-assistant.txt` serves them unchanged. A builder reads one
CSV, filters its rows, picks the columns below, and never reads a name
column.

**`cambridge-classification`**, from `cambridge-pb/ideas.csv`:

- Keeps only the latest `PB Cycle` (PB13 today). One cycle keeps the label
  list one a single real decision configured; see Known issues for what that
  excludes.
- Drops ideas whose `Project Description` has fewer than 10 words ("more
  bike!" grounds no reason), ideas whose text holds an email address or phone
  number, and every repeat of an earlier title (83 repeats in PB13). 1,145
  PB13 ideas leave 956 to sample from.
- The label is `Committee`. The `{{categories}}` list is that cycle's
  distinct committees, sorted (four in PB13).
- `{{input}}` is `Title: <Project Title>` and `Summary: <Project
  Description>`, the same shape as the hand-written cases.
- Checks: `contains "CLASSIFICATION: <Committee>"`, plus a rubric asking for
  a reason grounded in the text.

**`la-fires-classification`**, from
`engaged-ca-la-fires/wildfire_agenda_setting_comments.csv`:

- The label is `TOPIC`, assigned by the state's AI clustering, so a pass
  means agreement with that clustering, not correctness.
- `{{categories}}` is every distinct `TOPIC` in the file, sorted (eleven).
- `{{input}}` is `Comment: <COMMENT>`. Checks match Cambridge.

**`state-employees-summarization`**, from
`engaged-ca-state-employees/State_employees_all_ideas.csv`, where each row is
one extracted idea linked to its source comment:

- Keeps rows with both `COMMENT` and `IDEA_TEXT`, then keeps only comments
  with exactly one extracted idea, so the reference is unambiguous. This
  drops the hard multi-idea comments; see Known issues.
- `{{input}}` is `Comment: <COMMENT>`; the task asks for the concrete idea
  in one or two sentences.
- The only check is a rubric: state the same idea as the published
  `IDEA_TEXT`, with no added proposals and no dropped essential detail.
  There is no exact-match column for this task.
- The first entry of `IDEA_MAIN_THEMES_LIST` spreads the sample across
  themes; it does not appear in the case.

One real row, end to end. The ideas file holds:

```csv
IDEA_COMMENT_ID,COMMENT,IDEA_TEXT,...
4597,"Utilizing SharePoint sites to house and share project files ...","Use SharePoint sites to store and share project files ..."
```

and the builder writes:

```yaml
- description: "State employee comment 4597: extract the idea"
  vars:
    task: Summarize the comment as one or two sentences stating the concrete idea it proposes.
    input: "Comment: Utilizing SharePoint sites to house and share project files ..."
  assert:
    - type: llm-rubric
      value: 'States the same idea as this reference, ...: "Use SharePoint sites to store and share project files ..."'
```

### Sampling

`samplePerLabel` groups the filtered rows by label, sorts the label values,
shuffles each group with a seeded generator (mulberry32), and takes up to
`--per-label` rows from each (default 2, seed 1). The same seed always yields
the same cases; rows with an empty label are dropped. Each output file's
header records the seed and per-label count. With the defaults the three
builders produce 8, 22, and 20 cases: 50 in all.

## Known issues

Review of 2026-12-01. These are limits of the current generator, not of the
datasets.

- **Label-prefix false positives.** The classification check is
  `contains: "CLASSIFICATION: <label>"`. When one real label is a prefix of
  another, a wrong answer with the longer label passes the shorter label's
  check. The labels come straight from the data, so a new dataset can
  introduce this silently. An equality check on the first line would close it.
- **The summarization builder samples the easy stratum.** It keeps only
  comments with exactly one extracted idea, so the reference is unambiguous.
  The cost is that multi-idea comments, where summarization is hardest, never
  appear in the suite.
- **Cambridge uses the latest cycle only**, for both the rows and the
  committee list. That matches how one real decision configures its
  categories, but it never tests other cycles' label sets. Committee names
  also drift between cycles ("Facilities, Parks & Recreation" in PB13,
  "Facilities, Parks, and Recreation" in PB12), so mixing cycles needs a
  name map first.
- **Cambridge labels can be ambiguous.** Some ideas fit two committees (a
  water fountain by the soccer fields is labeled Community Resources, not
  Facilities, Parks & Recreation). A failed case can be a fair disagreement
  with the label; read the grader's reason before counting it against a model.
- **PB13 is mid-cycle.** Every PB13 idea is "In review by PB13 Delegates", so
  the latest cycle has no screening outcome to test yet.
- **No merge builder.** The catalog marks Toulouse (public) and Barcelona
  (blocked) as merge-candidate sources, and merge is the task with no ground
  truth at all, but no builder exists yet.
- **Zip extraction flattens paths.** `download.ts` writes every archive entry
  by its basename, so an archive with the same file name in two directories
  would silently overwrite one. The cataloged archives are safe today; check
  this when adding a dataset that ships a zip.

## Add a dataset

1. Add an entry to `catalog.yaml` with every field in the table above.
2. Run `just download <id>` and check the files and `manifest.json`.
3. Record the columns you verified under `files[].columns`.
4. If the data grounds a task, add a builder to `scripts/build-cases.ts`.
