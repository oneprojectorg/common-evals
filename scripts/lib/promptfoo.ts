// Shared readers for Promptfoo results files, used by export-scores,
// report-costs, and save-run. Promptfoo has moved the results array between
// versions, so every accessor here tolerates both layouts.

import { readFile } from "node:fs/promises";

export type ResultItem = Record<string, unknown>;

export interface ScoreRow {
	model: string;
	task: string;
	success: boolean;
	score: number;
}

export interface Aggregate {
	cases: number;
	passes: number;
	scoreSum: number;
}

export interface ModelCost {
	cases: number;
	provider: number;
	graderPrompt: number;
	graderCompletion: number;
	unpriced: number;
}

export const readResultsFile = async (path: string): Promise<Record<string, unknown>> =>
	JSON.parse(await readFile(path, "utf8")) as Record<string, unknown>;

/** The flat per-result array of a Promptfoo results file, across versions. */
export const resultItems = (json: Record<string, unknown>): ResultItem[] => {
	const results = (json.results ?? json) as Record<string, unknown>;
	const items = (Array.isArray(results) ? results : results.results) as ResultItem[] | undefined;
	if (!Array.isArray(items)) throw new Error("no results array in input; is this a Promptfoo output file?");
	return items;
};

/** The provider's label, or its id when it has none. */
export const modelName = (item: ResultItem): string => {
	const provider = item.provider as Record<string, unknown> | string | undefined;
	return typeof provider === "string" ? provider : String(provider?.label ?? provider?.id ?? "unknown");
};

/** Task label from the case's task instruction; see prompts/proposal-assistant.txt. */
export const taskLabel = (task: string): string => {
	if (/^classify/i.test(task)) return "classification";
	if (/^summarize/i.test(task)) return "summarization";
	if (/merge/i.test(task)) return "merge";
	return "other";
};

export const itemVars = (item: ResultItem): Record<string, unknown> => {
	const testCase = (item.testCase ?? item.test ?? {}) as Record<string, unknown>;
	return (item.vars ?? testCase.vars ?? {}) as Record<string, unknown>;
};

export const scoreRows = (items: ResultItem[]): ScoreRow[] =>
	items.map((item) => ({
		model: modelName(item),
		task: taskLabel(String(itemVars(item).task ?? "")),
		success: Boolean(item.success),
		score: Number(item.score ?? 0),
	}));

/** Per model and task, plus an "all" task per model, keyed `model\0task`. */
export const aggregateScores = (rows: ScoreRow[]): Map<string, Aggregate> => {
	const groups = new Map<string, Aggregate>();
	for (const row of rows) {
		for (const task of [row.task, "all"]) {
			const key = `${row.model}\u0000${task}`;
			const group = groups.get(key) ?? { cases: 0, passes: 0, scoreSum: 0 };
			group.cases += 1;
			if (row.success) group.passes += 1;
			group.scoreSum += row.score;
			groups.set(key, group);
		}
	}
	return groups;
};

const csvField = (value: string): string => (/[",\n]/.test(value) ? `"${value.replaceAll('"', '""')}"` : value);

/** model,task,cases,passes,pass_rate,mean_score rows for the rubric spreadsheet. */
export const scoresCsv = (rows: ScoreRow[]): string => {
	const groups = aggregateScores(rows);
	const lines = ["model,task,cases,passes,pass_rate,mean_score"];
	for (const key of [...groups.keys()].sort()) {
		const [model, task] = key.split("\u0000");
		const { cases, passes, scoreSum } = groups.get(key)!;
		lines.push(
			[
				csvField(model),
				task,
				String(cases),
				String(passes),
				(passes / cases).toFixed(3),
				(scoreSum / cases).toFixed(3),
			].join(","),
		);
	}
	return lines.join("\n") + "\n";
};

/** Provider cost and grader token counts per model. */
export const modelCosts = (items: ResultItem[]): Map<string, ModelCost> => {
	const models = new Map<string, ModelCost>();
	for (const item of items) {
		const model = modelName(item);
		const entry = models.get(model) ?? { cases: 0, provider: 0, graderPrompt: 0, graderCompletion: 0, unpriced: 0 };
		entry.cases += 1;
		if (typeof item.cost === "number" && Number.isFinite(item.cost)) entry.provider += item.cost;
		else entry.unpriced += 1;
		const grading = (item.gradingResult ?? {}) as Record<string, unknown>;
		for (const comp of (grading.componentResults ?? []) as Record<string, unknown>[]) {
			const tokens = comp.tokensUsed as Record<string, number> | undefined;
			entry.graderPrompt += tokens?.prompt ?? 0;
			entry.graderCompletion += tokens?.completion ?? 0;
		}
		models.set(model, entry);
	}
	return models;
};

/** Grading dollars for one model at the grader's price per million tokens. */
export const graderCost = (entry: ModelCost, priceIn: number, priceOut: number): number =>
	(entry.graderPrompt * priceIn + entry.graderCompletion * priceOut) / 1e6;
