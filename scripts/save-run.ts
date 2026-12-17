// Save a Promptfoo results file as one run of the results site.
//
//   node scripts/save-run.ts                                  # reads results/matrix.json
//   node scripts/save-run.ts --name generated --grader huggingface:chat:zai-org/GLM-5.3
//
// Writes runs/<id>/run.json and runs/<id>/scores.csv, then prints the run
// directory on stdout so `just publish` can commit it. The id is the eval's
// start time (UTC), plus --name when given. run.json keeps only what the site
// renders: per-model scores and costs, and each case's output and grader
// reasons. The raw file is left out because it carries HTTP headers and local
// paths, and is several times larger.

import { float, parse, string } from "@thi.ng/args";
import { execFileSync } from "node:child_process";
import { mkdir, writeFile } from "node:fs/promises";
import { join } from "node:path";
import {
	type ResultItem,
	aggregateScores,
	graderCost,
	itemVars,
	modelCosts,
	modelName,
	readResultsFile,
	resultItems,
	scoreRows,
	scoresCsv,
	taskLabel,
} from "./lib/promptfoo.ts";

const specs = {
	input: string({ alias: "i", desc: "Promptfoo results JSON", default: "results/matrix.json" }),
	out: string({ alias: "o", desc: "Directory that holds the runs", default: "runs" }),
	name: string({ alias: "n", desc: "Suffix for the run id, for example the suite", default: "" }),
	config: string({ desc: "Promptfoo config the run used, recorded on the site", default: "promptfooconfig.yaml" }),
	grader: string({ desc: "Grader the run used; read from the results when empty", default: "" }),
	graderIn: float({ desc: "Grader price per 1M prompt tokens", default: 0.9 }),
	graderOut: float({ desc: "Grader price per 1M completion tokens", default: 4.0 }),
};

const round = (value: number, digits = 4): number => Number(value.toFixed(digits));

const gitCommit = (): string => {
	try {
		return execFileSync("git", ["rev-parse", "--short", "HEAD"], { encoding: "utf8" }).trim();
	} catch {
		return "";
	}
};

/** The grader Promptfoo recorded on the first case's options. */
const recordedGrader = (items: ResultItem[]): string => {
	for (const item of items) {
		const testCase = (item.testCase ?? {}) as Record<string, unknown>;
		const options = (testCase.options ?? {}) as Record<string, unknown>;
		const provider = options.provider as Record<string, unknown> | string | undefined;
		const id = typeof provider === "string" ? provider : provider?.id;
		if (id) return String(id);
	}
	return "";
};

/** Promptfoo served the answer from its cache, so its latency is not the model's. */
const isCached = (item: ResultItem): boolean => Boolean((item.response as Record<string, unknown> | undefined)?.cached);

const caseResult = (item: ResultItem) => {
	const response = (item.response ?? {}) as Record<string, unknown>;
	const grading = (item.gradingResult ?? {}) as Record<string, unknown>;
	const checks = ((grading.componentResults ?? []) as Record<string, unknown>[]).map((comp) => {
		const assertion = (comp.assertion ?? {}) as Record<string, unknown>;
		return {
			type: String(assertion.type ?? ""),
			value: typeof assertion.value === "string" ? assertion.value : JSON.stringify(assertion.value ?? ""),
			pass: Boolean(comp.pass),
			score: round(Number(comp.score ?? 0), 3),
			reason: String(comp.reason ?? ""),
		};
	});
	return {
		success: Boolean(item.success),
		score: round(Number(item.score ?? 0), 3),
		output: typeof response.output === "string" ? response.output : JSON.stringify(response.output ?? ""),
		error: item.error ? String(item.error) : "",
		latencyMs: Number(item.latencyMs ?? 0),
		cached: isCached(item),
		checks,
	};
};

const main = async (): Promise<number> => {
	const parsed = parse(specs, process.argv, {
		usageOpts: { color: false, prefix: "Usage: node scripts/save-run.ts [options]\n\n" },
	});
	if (!parsed) return 0;
	const { result: opts } = parsed;

	const json = await readResultsFile(opts.input);
	const items = resultItems(json);
	const metadata = (json.metadata ?? {}) as Record<string, unknown>;
	const createdAt = String(metadata.evaluationCreatedAt ?? metadata.exportedAt ?? new Date().toISOString());
	const stamp = createdAt.slice(0, 19).replace("T", "-").replaceAll(":", "");
	const id = opts.name ? `${stamp}-${opts.name.replace(/[^a-z0-9-]+/gi, "-").toLowerCase()}` : stamp;

	const rows = scoreRows(items);
	const groups = aggregateScores(rows);
	const costs = modelCosts(items);
	const tasks = [...new Set(rows.map((row) => row.task))].sort();

	// Latency of live calls only; cached answers return in a few milliseconds.
	const latency = new Map<string, number[]>();
	const cachedCount = new Map<string, number>();
	for (const item of items) {
		const name = modelName(item);
		if (isCached(item)) {
			cachedCount.set(name, (cachedCount.get(name) ?? 0) + 1);
			continue;
		}
		const list = latency.get(name) ?? [];
		list.push(Number(item.latencyMs ?? 0));
		latency.set(name, list);
	}

	const models = [...costs.keys()].sort().map((name) => {
		const cost = costs.get(name)!;
		const all = groups.get(`${name}\u0000all`)!;
		const byTask = Object.fromEntries(
			tasks.flatMap((task) => {
				const group = groups.get(`${name}\u0000${task}`);
				if (!group) return [];
				return [[task, { cases: group.cases, passes: group.passes, meanScore: round(group.scoreSum / (group.cases || 1), 3), ungraded: group.ungraded }]];
			}),
		);
		const latencies = latency.get(name) ?? [];
		const grading = graderCost(cost, opts.graderIn, opts.graderOut);
		return {
			name,
			cases: all.cases,
			passes: all.passes,
			meanScore: round(all.scoreSum / (all.cases || 1), 3),
			ungraded: all.ungraded,
			tasks: byTask,
			meanLatencyMs: latencies.length ? Math.round(latencies.reduce((sum, value) => sum + value, 0) / latencies.length) : null,
			cached: cachedCount.get(name) ?? 0,
			cost: { provider: round(cost.provider), grading: round(grading), total: round(cost.provider + grading), unpriced: cost.unpriced },
		};
	});

	// One entry per test case, with every model's result on it.
	const cases = new Map<string, { description: string; task: string; input: string; results: Record<string, ReturnType<typeof caseResult>> }>();
	for (const item of items) {
		const testCase = (item.testCase ?? {}) as Record<string, unknown>;
		const vars = itemVars(item);
		const key = `${item.promptId ?? ""}:${item.testIdx ?? cases.size}`;
		const entry = cases.get(key) ?? {
			description: String(testCase.description ?? `case ${item.testIdx ?? cases.size}`),
			task: taskLabel(String(vars.task ?? "")),
			input: String(vars.input ?? ""),
			results: {},
		};
		entry.results[modelName(item)] = caseResult(item);
		cases.set(key, entry);
	}

	const run = {
		id,
		name: opts.name,
		evalId: String(json.evalId ?? ""),
		createdAt,
		config: opts.config,
		grader: { id: opts.grader || recordedGrader(items), priceIn: opts.graderIn, priceOut: opts.graderOut },
		promptfooVersion: String(metadata.promptfooVersion ?? ""),
		gitCommit: gitCommit(),
		tasks,
		models,
		cases: [...cases.values()],
	};

	const dir = join(opts.out, id);
	await mkdir(dir, { recursive: true });
	await writeFile(join(dir, "run.json"), JSON.stringify(run, null, 1) + "\n");
	await writeFile(join(dir, "scores.csv"), scoresCsv(rows));
	console.log(dir);
	return 0;
};

main().then(
	(code) => process.exit(code),
	(error) => {
		console.error((error as Error).message);
		process.exit(1);
	},
);
