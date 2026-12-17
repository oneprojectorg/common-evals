// Turn a Promptfoo results file into model x task score rows for the rubric
// spreadsheet (Category Scores tab).
//
//   node scripts/export-scores.ts                          # reads results/matrix.json
//   node scripts/export-scores.ts --input other.json --out scores.csv
//
// Produce the input with `just eval-matrix`, which writes results/matrix.json.
// Each row is one model on one task: case count, passes, pass rate, and mean
// score. An "all" row per model aggregates its tasks. The task label comes
// from each case's {{task}} instruction, which is stable across the
// hand-written and generated suites.

import { parse, string } from "@thi.ng/args";
import { writeFile } from "node:fs/promises";
import { readResultsFile, resultItems, scoreRows, scoresCsv } from "./lib/promptfoo.ts";

const specs = {
	input: string({ alias: "i", desc: "Promptfoo results JSON", default: "results/matrix.json" }),
	out: string({ alias: "o", desc: "Write CSV here instead of stdout", default: "" }),
};

const main = async (): Promise<number> => {
	const parsed = parse(specs, process.argv, {
		usageOpts: { color: false, prefix: "Usage: node scripts/export-scores.ts [options]\n\n" },
	});
	if (!parsed) return 0;
	const { result: opts } = parsed;

	const csv = scoresCsv(scoreRows(resultItems(await readResultsFile(opts.input))));
	if (opts.out) {
		await writeFile(opts.out, csv);
		console.log(`wrote ${opts.out}`);
	} else {
		process.stdout.write(csv);
	}
	return 0;
};

main().then(
	(code) => process.exit(code),
	(error) => {
		console.error((error as Error).message);
		process.exit(1);
	},
);
