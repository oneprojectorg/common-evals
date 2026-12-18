# Run from the repository root. `just install` brings in the toolchain; see Brewfile.
set shell := ["bash", "-cu"]

# Load the provider API keys from .env.local (gitignored; copy .env.example).
# A key already exported in the shell wins over the file, so per-run overrides
# still work. The file is optional; recipes behave as before without it.
set dotenv-filename := ".env.local"

# One fixed grader for every comparison recipe, so a score difference means the
# model differed, not the judge. Needs HF_TOKEN. Override it per run,
# for example to grade with Claude Opus 5.5 (needs ANTHROPIC_API_KEY):
#   just grader=anthropic:messages:claude-opus-5-5 eval-matrix
grader := "huggingface:chat:zai-org/GLM-5.3"

# Output token limit for every OpenAI-compatible call: the Together AI, Hugging
# Face, and llama-server models and the GLM grader. Promptfoo's default is 1024,
# which reasoning models (Mistral Large 4, Kimi K3, GLM-5.3) spend on thinking
# and then return no answer or a truncated grade. 4096 fits llama-server's 8K
# context. A value exported in the shell wins.
export OPENAI_MAX_TOKENS := env("OPENAI_MAX_TOKENS", "4096")

# Which test suite the eval recipes run. The default is the hand-written
# starter cases. To run the cases built from the catalog datasets instead
# (run `just build-cases` first):
#   just config=promptfooconfig.generated.yaml eval-matrix
config := "promptfooconfig.yaml"

# The models `publish` runs, as one --filter-providers pattern: Claude Opus 5.5,
# Claude Sonnet 5.5, and, on Hugging Face's router, Kimi K3, GLM-5.3 Flash,
# Mistral Large 4 (router-only), and Thinking Machines' Inkling, Inkling 2
# Small, and Inkling 2 Mini. The set needs ANTHROPIC_API_KEY and HF_TOKEN,
# which the grader uses too. Apertus v1.5 70B is out until a router provider
# serves it again (none did on 2026-12-17).
# Override it per run, for example
#   just publish_models="claude-opus-5-5|DeepSeek-V4" publish
publish_models := "claude-opus-5-5|claude-sonnet-5-5|huggingface:.*Kimi-K3$|huggingface:.*GLM-5.3-Flash|huggingface:.*Mistral-Large-4|huggingface:.*thinkingmachines/Inkling$|huggingface:.*Inkling-2-Small|huggingface:.*Inkling-2-Mini"

# Limits eval-matrix to these providers (a --filter-providers pattern) instead
# of every provider whose key is set. `publish` sets it to publish_models.
matrix_models := ""

# Install the Homebrew toolchain (Brewfile), the npm and the site's pipenv dependencies.
install:
    brew bundle install --file=Brewfile
    npm install
    cd site && pipenv sync

# Run Anthropic Claude Sonnet 5.5, the default. Set ANTHROPIC_API_KEY and HF_TOKEN (grader).
eval:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "claude-sonnet-5-5" --grader "{{grader}}"

# Run Anthropic Claude Opus 5.5. Set ANTHROPIC_API_KEY and HF_TOKEN (grader).
eval-opus:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "claude-opus-5-5" --grader "{{grader}}"

# Run Google Gemini 3.6 Flash only. Set GOOGLE_API_KEY and HF_TOKEN (grader).
eval-gemini:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "gemini-3.6-flash" --grader "{{grader}}"

# Run OpenAI GPT-6 Luna only. Set OPENAI_API_KEY and HF_TOKEN (grader).
eval-openai:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "gpt-6-luna" --grader "{{grader}}"

# Run Together AI GLM-5.3 only. Set TOGETHER_API_KEY and HF_TOKEN (grader).
# GLM judges its own answers here, so compare its rubric scores with care.
eval-glm:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "togetherai:zai-org/GLM-5.3$" --grader "{{grader}}"

# Run Together AI GLM-5.3 Flash only. Set TOGETHER_API_KEY and HF_TOKEN; the grader is its larger sibling GLM-5.3.
eval-glm-flash:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "togetherai:.*GLM-5.3-Flash" --grader "{{grader}}"

# Run Together AI DeepSeek V4 Pro only. Set TOGETHER_API_KEY and HF_TOKEN (grader).
eval-deepseek:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "DeepSeek-V4" --grader "{{grader}}"

# Run Together AI Kimi K3 only. Set TOGETHER_API_KEY and HF_TOKEN (grader).
eval-kimi:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "togetherai:.*Kimi-K3" --grader "{{grader}}"

# Run Together AI Inkling 2 Small (Thinking Machines) only. Set TOGETHER_API_KEY and HF_TOKEN (grader).
eval-inkling-2-small:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "togetherai:.*Inkling-2-Small" --grader "{{grader}}"

# Run and grade GLM-5.3 on Hugging Face's router. Set HF_TOKEN; no other key needed.
# GLM judges its own answers here, so compare its rubric scores with care.
eval-hf-glm:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "huggingface:.*GLM-5.3$" --grader "huggingface:chat:zai-org/GLM-5.3"

# Run GLM-5.3 Flash on Hugging Face's router only. Set HF_TOKEN; no other key
# needed, because its larger sibling GLM-5.3 grades on the router too.
eval-hf-glm-flash:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "huggingface:.*GLM-5.3-Flash" --grader "huggingface:chat:zai-org/GLM-5.3"

# Run Qwen3.8 2.4T on Hugging Face's router only. Set HF_TOKEN; the grader uses it too.
eval-hf-qwen:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "huggingface:.*Qwen3.8-2.4T" --grader "{{grader}}"

# Run Qwen3.8 27B on Hugging Face's router only. Set HF_TOKEN; the grader uses it too.
eval-hf-qwen-27b:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "huggingface:.*Qwen3.8-27B" --grader "{{grader}}"

# Run Qwen3.6 35B A3B on Hugging Face's router only. Set HF_TOKEN; the grader uses it too.
eval-hf-qwen36:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "huggingface:.*Qwen3.6-35B" --grader "{{grader}}"

# Run Apertus v1.5 70B on Hugging Face's router only. Set HF_TOKEN; the grader uses it too.
eval-hf-apertus:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "huggingface:.*Apertus" --grader "{{grader}}"

# Run Inkling 2 Small (Thinking Machines) on Hugging Face's router only. Set
# HF_TOKEN; no other key needed, because GLM-5.3 grades on the router too.
eval-hf-inkling:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "huggingface:.*Inkling-2-Small" --grader "huggingface:chat:zai-org/GLM-5.3"

# Run Inkling 2 Mini (Thinking Machines) on Hugging Face's router only. Set HF_TOKEN; the grader uses it too.
eval-hf-inkling-mini:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "huggingface:.*Inkling-2-Mini" --grader "{{grader}}"

# Run the full Inkling (Thinking Machines) on Hugging Face's router only. Set HF_TOKEN; the grader uses it too.
eval-hf-inkling-full:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "huggingface:.*thinkingmachines/Inkling$" --grader "{{grader}}"

# Run Kimi K3 on Hugging Face's router only. Set HF_TOKEN; the grader uses it too.
eval-hf-kimi:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "huggingface:.*Kimi-K3$" --grader "{{grader}}"

# Run Mistral Large 4 on Hugging Face's router only. Set HF_TOKEN; the grader uses it too.
eval-hf-mistral:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "huggingface:.*Mistral-Large-4" --grader "{{grader}}"

# Run Mistral 5 Flash on Hugging Face's router only. Set HF_TOKEN; the grader uses it too.
eval-hf-mistral5:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "huggingface:.*NemoChonk" --grader "{{grader}}"

# Run the comparison providers whose API keys are set and write results/matrix.json. The grader's key is required; ANTHROPIC_API_KEY, OPENAI_API_KEY, GOOGLE_API_KEY, TOGETHER_API_KEY, and HF_TOKEN each add their models.
eval-matrix:
    #!/usr/bin/env bash
    set -euo pipefail
    case "{{grader}}" in
        anthropic:*) grader_key="${ANTHROPIC_API_KEY:-}"; grader_key_name="ANTHROPIC_API_KEY" ;;
        huggingface:*) grader_key="${HF_TOKEN:-}${HF_API_TOKEN:-}"; grader_key_name="HF_TOKEN or HF_API_TOKEN" ;;
        openai:*) grader_key="${OPENAI_API_KEY:-}"; grader_key_name="OPENAI_API_KEY" ;;
        google:*) grader_key="${GOOGLE_API_KEY:-}"; grader_key_name="GOOGLE_API_KEY" ;;
        togetherai:*) grader_key="${TOGETHER_API_KEY:-}"; grader_key_name="TOGETHER_API_KEY" ;;
        *) grader_key="unchecked"; grader_key_name="" ;;
    esac
    if [ -z "$grader_key" ]; then
        echo "$grader_key_name is not set; the grader {{grader}} needs it" >&2
        exit 1
    fi
    if [ -n "{{matrix_models}}" ]; then
        filter="{{matrix_models}}"
    else
        providers=()
        [ -n "${ANTHROPIC_API_KEY:-}" ] && providers+=("anthropic:") || echo "ANTHROPIC_API_KEY not set; skipping the Claude models"
        [ -n "${OPENAI_API_KEY:-}" ] && providers+=("gpt-6-luna") || echo "OPENAI_API_KEY not set; skipping GPT-6 Luna"
        [ -n "${GOOGLE_API_KEY:-}" ] && providers+=("google:") || echo "GOOGLE_API_KEY not set; skipping Gemini 3.6 Flash"
        [ -n "${TOGETHER_API_KEY:-}" ] && providers+=("togetherai:") || echo "TOGETHER_API_KEY not set; skipping the Together AI models"
        [ -n "${HF_TOKEN:-}${HF_API_TOKEN:-}" ] && providers+=("huggingface:") || echo "HF_TOKEN not set; skipping the Hugging Face models"
        if [ ${#providers[@]} -eq 0 ]; then
            echo "no provider API keys are set; nothing to run" >&2
            exit 1
        fi
        filter=$(IFS='|'; echo "${providers[*]}")
    fi
    echo "running the providers matching: $filter"
    mkdir -p results
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "$filter" --grader "{{grader}}" --output results/matrix.json
    node scripts/report-costs.ts --input results/matrix.json

# Run every suite (the starter cases plus the generated catalog cases) across
# every model whose API key is set, in one matrix run. Rebuilds the generated
# cases and configs first; the datasets come from `just download`.
eval-all: build-cases
    just config=promptfooconfig.all.yaml grader="{{grader}}" eval-matrix

# Turn results/matrix.json into model x task CSV rows for the rubric spreadsheet.
scores:
    node scripts/export-scores.ts --input results/matrix.json

# Print the dollar cost of the last matrix run, per model and in total.
# Pass the grader's prices when it is not GLM-5.3 on Hugging Face's router, for
# example `just costs --grader-in 0.12 --grader-out 0.38` after a Flash-graded run.
costs *args:
    node scripts/report-costs.ts --input results/matrix.json {{args}}

# Label the run with --name, and pass the grader's prices like `just costs` when
# it is not GLM-5.3 on Hugging Face's router, for example `just save-run --name generated`.
# Save results/matrix.json as a dated run under runs/ for the results site.
save-run *args:
    node scripts/save-run.ts --input results/matrix.json --config {{config}} --grader "{{grader}}" {{args}}

# A push to main rebuilds the results site (.github/workflows/pages.yml). Runs
# publish_models; a missing key stops the run instead of publishing a partial
# set. Takes the save-run options, for example
# `just config=promptfooconfig.generated.yaml publish --name generated`.
# Run the published model set, save the run under runs/, then commit and push only that run.
publish *args:
    #!/usr/bin/env bash
    set -euo pipefail
    models="{{publish_models}}"
    # The key each alternative needs. A huggingface: prefix wins, so a router
    # model named like a Together AI one (Kimi K3) asks for HF_TOKEN only.
    missing=()
    need() { [ -z "${!1:-}" ] && [[ ! " ${missing[*]} " =~ " $1 " ]] && missing+=("$1"); return 0; }
    IFS='|' read -ra alternatives <<< "$models"
    for alt in "${alternatives[@]}"; do
        case "$alt" in
            huggingface:*) [ -n "${HF_API_TOKEN:-}" ] || need HF_TOKEN ;;
            *claude*|anthropic:*) need ANTHROPIC_API_KEY ;;
            togetherai:*|*DeepSeek*|*Kimi*) need TOGETHER_API_KEY ;;
            *gpt*|openai:*) need OPENAI_API_KEY ;;
            *gemini*|google:*) need GOOGLE_API_KEY ;;
        esac
    done
    if [ ${#missing[@]} -gt 0 ]; then
        echo "not set: ${missing[*]}; publish_models needs them" >&2
        exit 1
    fi
    # Promptfoo exits non-zero when any case fails; a failing case is a result
    # to publish, not an error.
    PROMPTFOO_FAILED_TEST_EXIT_CODE=0 just config={{config}} grader="{{grader}}" matrix_models="$models" eval-matrix
    run_dir=$(node scripts/save-run.ts --input results/matrix.json --config {{config}} --grader "{{grader}}" {{args}})
    git add "$run_dir"
    git commit -m "chore(results): add eval run $(basename "$run_dir")" -- "$run_dir"
    git push -u origin HEAD
    branch=$(git rev-parse --abbrev-ref HEAD)
    if [ "$branch" != "main" ]; then
        echo "pushed $run_dir to $branch; the site rebuilds when it reaches main"
    fi

# Run every suite (like eval-all) on publish_models and publish it as one run.
publish-all: build-cases
    just config=promptfooconfig.all.yaml grader="{{grader}}" publish_models="{{publish_models}}" publish --name all

# 12 ideas per committee from Cambridge's latest cycle, seed 1: 48 cases.
# Run the Cambridge classification suite on publish_models and publish it as one run.
publish-cambridge:
    node scripts/build-cases.ts --per-label 12 --seed 1 cambridge-classification
    just config=promptfooconfig.generated.yaml grader="{{grader}}" publish_models="{{publish_models}}" publish --name cambridge

# Build the results site from runs/ into site/output/.
site:
    cd site && pipenv run pelican content

# Serve the results site on http://localhost:8000 and rebuild it on change.
site-serve:
    cd site && pipenv run pelican --listen --autoreload

# Serve Apertus 1.5 8B (text-only GGUF) on port 8080 for eval-local. First run downloads ~8.5 GB.
serve-apertus:
    llama-server --hf-repo andreasmartin/apertus-v1.5-8b-text-Q8_0-GGUF --hf-file apertus-v1.5-8b-text-q8_0.gguf --alias local-model --port 8080 -c 8192 --jinja

# Caching is off because the local-model alias can point at any model, so cached answers would be stale.
# Run and grade with llama-server only. Start it on port 8080 first, for example with `just serve-apertus`.
eval-local:
    npx --yes promptfoo@latest eval -c {{config}} --filter-providers "local-model" --grader "openai:chat:local-model" -j 1 --no-cache

# Open the latest evaluation results in Promptfoo's web viewer.
view:
    npx --yes promptfoo@latest view

# Validate the YAML configuration without making model calls.
validate:
    npx --yes promptfoo@latest validate -c {{config}}

# Print the dataset catalog (data/catalog.yaml) with access status and file counts.
catalog:
    node scripts/download.ts --list

# Download one or more catalog datasets into data/raw/<id>/, for example `just download cambridge-pb`.
download +ids:
    node scripts/download.ts {{ids}}

# Download every public dataset in the catalog (about 600 MB; Habermas Machine is most of it).
download-all:
    node scripts/download.ts --all

# Build Promptfoo test files under tests/generated/ from the downloaded datasets.
build-cases *args:
    node scripts/build-cases.ts {{args}}

# Run the generated cases against one or more models in one run, rebuilding the
# cases first like eval-all. The default, hf-glm-5.3, is GLM-5.3 on Hugging
# Face's router: it needs only HF_TOKEN and, when it runs alone, grades its own
# answers like eval-hf-glm, so compare its rubric scores with care. The other
# names match the eval-* recipes above; `local` needs llama-server on port 8080
# (`just serve-apertus`). Any other value is passed to --filter-providers as is.
# With more than one model the fixed grader scores every row, so the scores are
# comparable, for example `just eval-generated hf-glm-5.3 sonnet deepseek`.
eval-generated *models="hf-glm-5.3": build-cases
    #!/usr/bin/env bash
    set -euo pipefail
    grader="{{grader}}"
    extra=()
    filters=()
    for model in {{models}}; do
        case "$model" in
            hf-glm-5.3|hf-glm) filters+=("huggingface:.*GLM-5.3$"); model_grader="huggingface:chat:zai-org/GLM-5.3" ;;
            hf-glm-5.3-flash|hf-glm-flash) filters+=("huggingface:.*GLM-5.3-Flash"); model_grader="huggingface:chat:zai-org/GLM-5.3" ;;
            sonnet) filters+=("claude-sonnet-5-5"); model_grader="{{grader}}" ;;
            opus) filters+=("claude-opus-5-5"); model_grader="{{grader}}" ;;
            gemini) filters+=("gemini-3.6-flash"); model_grader="{{grader}}" ;;
            openai) filters+=("gpt-6-luna"); model_grader="{{grader}}" ;;
            glm) filters+=("togetherai:zai-org/GLM-5.3$"); model_grader="{{grader}}" ;;
            glm-flash) filters+=("togetherai:.*GLM-5.3-Flash"); model_grader="{{grader}}" ;;
            deepseek) filters+=("DeepSeek-V4"); model_grader="{{grader}}" ;;
            kimi) filters+=("togetherai:.*Kimi-K3"); model_grader="{{grader}}" ;;
            inkling|inkling-2-small) filters+=("togetherai:.*Inkling-2-Small"); model_grader="{{grader}}" ;;
            hf-inkling) filters+=("huggingface:.*Inkling-2-Small"); model_grader="huggingface:chat:zai-org/GLM-5.3" ;;
            hf-inkling-mini) filters+=("huggingface:.*Inkling-2-Mini"); model_grader="{{grader}}" ;;
            hf-inkling-full) filters+=("huggingface:.*thinkingmachines/Inkling$"); model_grader="{{grader}}" ;;
            hf-qwen) filters+=("huggingface:.*Qwen3.8-2.4T"); model_grader="{{grader}}" ;;
            hf-qwen-27b) filters+=("huggingface:.*Qwen3.8-27B"); model_grader="{{grader}}" ;;
            hf-qwen36) filters+=("huggingface:.*Qwen3.6-35B"); model_grader="{{grader}}" ;;
            hf-apertus) filters+=("huggingface:.*Apertus"); model_grader="{{grader}}" ;;
            hf-kimi) filters+=("huggingface:.*Kimi-K3$"); model_grader="{{grader}}" ;;
            hf-mistral) filters+=("huggingface:.*Mistral-Large-4"); model_grader="{{grader}}" ;;
            local|local-model) filters+=("local-model"); model_grader="openai:chat:local-model"; extra=(-j 1 --no-cache) ;;
            *) filters+=("$model"); model_grader="{{grader}}" ;;
        esac
    done
    if [ ${#filters[@]} -eq 1 ]; then
        grader="$model_grader"
    fi
    filter=$(IFS='|'; echo "${filters[*]}")
    npx --yes promptfoo@latest eval -c promptfooconfig.generated.yaml --filter-providers "$filter" --grader "$grader" ${extra[@]+"${extra[@]}"}

# templates/slidy/ holds the W3C Slidy script, stylesheet, and icons, so the build needs no network and no pandoc
# HTTP support; --embed-resources inlines them. The theme is copied from oneproject-knowledge-base/templates/.
# Build a self-contained Slidy deck from a Markdown file, for example `just build-presentation presentations/common-evals.md`.
build-presentation FILE:
    pandoc -t slidy --embed-resources --standalone --variable slidy-url=templates/slidy --css templates/ef-cherie-slidy.css {{FILE}} -o {{replace(FILE, ".md", ".html")}}

# Rebuild the deck on how this repository works: presentations/common-evals.html.
presentation: (build-presentation "presentations/common-evals.md")

# Render the PlantUML sources in presentations/diagrams/ to SVG. Needs plantuml (Brewfile).
diagrams:
    plantuml -tsvg presentations/diagrams/*.puml

# Rebuild the eval-rigor deck, rendering its diagrams first: presentations/eval-rigor.html.
rigor-presentation: diagrams (build-presentation "presentations/eval-rigor.md")
