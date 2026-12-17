"""Render the saved eval runs (runs/<id>/run.json) as pages of the site.

scripts/save-run.ts writes each run. This plugin loads every run, puts them
in the template context as ``eval_runs`` (newest first) and ``latest_run``,
writes one page per run from the ``run.html`` template, and copies each run's
run.json and scores.csv next to its page for download.
"""

import json
import shutil
from pathlib import Path

from pelican import signals
from pelican.generators import Generator


def _load_runs(path: Path) -> list[dict]:
    runs = []
    for run_file in sorted(path.glob("*/run.json")):
        run = json.loads(run_file.read_text(encoding="utf-8"))
        run["source_dir"] = run_file.parent
        run["url"] = f"runs/{run['id']}/"
        run["save_as"] = f"runs/{run['id']}/index.html"
        run["passes"] = sum(model["passes"] for model in run["models"])
        run["cases_total"] = sum(model["cases"] for model in run["models"])
        run["cost_total"] = sum(model["cost"]["total"] for model in run["models"])
        # Best model first: pass rate, then mean score.
        run["models"].sort(key=lambda m: (-m["passes"] / m["cases"], -m["meanScore"], m["name"]))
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
