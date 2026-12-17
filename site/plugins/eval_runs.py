"""Render the saved eval runs (runs/<id>/run.json) as pages of the site.

scripts/save-run.ts writes each run. This plugin loads every run, puts them
in the template context as ``eval_runs`` (newest first) and ``latest_run``,
writes one page per run from the ``run.html`` template, and copies each run's
run.json and scores.csv next to its page for download.
"""

import json
import re
import shutil
from pathlib import Path

from pelican import signals
from pelican.generators import Generator

# A grader check that failed because the grader gave no usable verdict: no
# reply (it spent its token budget reasoning), the reply-format template echoed
# back ("string"), or JSON Promptfoo could not parse. Keep in step with
# GRADER_ERROR in scripts/lib/promptfoo.ts.
GRADER_ERROR = re.compile(r"^(no output|string|null|could not extract json.*|)$", re.IGNORECASE | re.DOTALL)
MODEL_GRADED = {"llm-rubric", "model-graded-closedqa", "factuality", "g-eval"}


def _mark_grader_errors(run: dict) -> None:
    """Flag results the grader failed to judge, and score models on the rest.

    A result is ungraded when every check it failed is a model-graded check
    with a grader-error reason: the model may well have answered correctly.
    Pass rates and mean scores then count graded results only.
    """
    totals: dict[tuple[str, str], dict] = {}
    for case in run["cases"]:
        for name, result in case["results"].items():
            failed = [check for check in result["checks"] if not check["pass"]]
            for check in failed:
                check["grader_error"] = check["type"] in MODEL_GRADED and bool(GRADER_ERROR.match(check["reason"].strip()))
            result["ungraded"] = bool(failed) and all(check["grader_error"] for check in failed)
            for task in (case["task"], "all"):
                total = totals.setdefault((name, task), {"cases": 0, "passes": 0, "score": 0.0, "ungraded": 0})
                if result["ungraded"]:
                    total["ungraded"] += 1
                    continue
                total["cases"] += 1
                total["passes"] += int(result["success"])
                total["score"] += result["score"]

    def apply(target: dict, total: dict) -> None:
        target["cases"], target["passes"], target["ungraded"] = total["cases"], total["passes"], total["ungraded"]
        target["meanScore"] = total["score"] / total["cases"] if total["cases"] else 0.0

    for model in run["models"]:
        apply(model, totals.get((model["name"], "all"), {"cases": 0, "passes": 0, "score": 0.0, "ungraded": 0}))
        for task, stats in model["tasks"].items():
            if (model["name"], task) in totals:
                apply(stats, totals[(model["name"], task)])
    run["ungraded_total"] = sum(model["ungraded"] for model in run["models"])


def _load_runs(path: Path) -> list[dict]:
    runs = []
    for run_file in sorted(path.glob("*/run.json")):
        run = json.loads(run_file.read_text(encoding="utf-8"))
        _mark_grader_errors(run)
        run["source_dir"] = run_file.parent
        run["url"] = f"runs/{run['id']}/"
        run["save_as"] = f"runs/{run['id']}/index.html"
        run["passes"] = sum(model["passes"] for model in run["models"])
        run["cases_total"] = sum(model["cases"] for model in run["models"])
        run["cost_total"] = sum(model["cost"]["total"] for model in run["models"])
        # Best model first: pass rate, then mean score.
        run["models"].sort(key=lambda m: (-m["passes"] / (m["cases"] or 1), -m["meanScore"], m["name"]))
        run["model_names"] = [model["name"] for model in run["models"]]
        runs.append(run)
    runs.sort(key=lambda run: run["createdAt"], reverse=True)
    return runs


class EvalRunsGenerator(Generator):
    def generate_context(self):
        runs_path = Path(self.settings["PATH"]).parent / self.settings["EVAL_RUNS_PATH"]
        self.runs = _load_runs(runs_path.resolve())
        self.context["eval_runs"] = self.runs
        self.context["latest_run"] = self.runs[0] if self.runs else None

    def generate_output(self, writer):
        template = self.get_template("run")
        for run in self.runs:
            writer.write_file(
                run["save_as"],
                template,
                self.context,
                run=run,
                relative_urls=self.settings["RELATIVE_URLS"],
            )
            target = Path(self.output_path) / "runs" / run["id"]
            target.mkdir(parents=True, exist_ok=True)
            for name in ("run.json", "scores.csv"):
                source = run["source_dir"] / name
                if source.exists():
                    shutil.copy2(source, target / name)


def _get_generators(_pelican):
    return EvalRunsGenerator


def register():
    signals.get_generators.connect(_get_generators)
