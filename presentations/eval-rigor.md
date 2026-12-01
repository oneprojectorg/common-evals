---
title: Common Evals
author: Ivan Willig
date: 2026-12-01
description: How the eval suite is glued together, and where it needs rigor.
---

# Three tasks

| Task | Check |
|---|---|
| Summarize a proposal for its card | word limit + LLM rubric |
| Classify into the decision's categories | exact label + rubric |
| Merge two proposals? | exact yes / no / insufficient + rubric |

# The pieces

![](presentations/diagrams/pieces.svg)

# One run

![](presentations/diagrams/run.svg)

# One fixed judge

![](presentations/diagrams/judge.svg)

- same judge for every model: a score gap means the model, not the judge
- open model: independent of the lab APIs under test

# Real data pipeline

![](presentations/diagrams/data.svg)

| Dataset | Gold label made by |
|---|---|
| Cambridge PB | staff |
| Engaged CA, state employees | AI |
| Engaged CA, LA Fires | AI |

# Status: it runs

GLM-5.3 Flash, this machine, Dec 1:

- 11 cases - 9 pass, 2 fail, 0 errors - 28 s - ~$0.01
- both failures: leaked reasoning blew the 90-word limit

# Rigor concerns {.dark}

# Concern: sample size

- 11 hand-written cases, ~61 with generated
- 1 trial per case, cached re-runs
- no error bars; 9/11 vs 10/11 is one case

# Concern: the judge

- judge agreement with humans: never measured
- one judge, no second opinion
- GLM and Claude rows can be self-graded

# Concern: gold labels

- hand-written cases: written by the prompt author
- LA Fires + state-employee labels: made by AI
- merge: no criteria defined anywhere, labels are guesses

# Concern: what a fail means

```
 fail = format miss  OR  task miss      (one bit, can't tell apart)
```

- today's 2 fails were formatting, not summarization
- no baselines: trivial strategy? human score? unknown

# Questions for Iza

1. How many cases / repeats before a model gap is real?
2. Cheapest way to validate the judge?
3. Adjudication protocol for merge labels?
4. Parse-then-score to split format from ability?
5. Held-out cases vs prompt overfitting?
6. BERTScore / ROUGE worth adding?

# Thanks!
