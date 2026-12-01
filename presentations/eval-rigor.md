---
title: Common Evals
author: Ivan Willig
date: 2026-12-01
description: How the eval suite is glued together, and where it needs rigor.
---

# Three tasks

Three places on Common where we want an LLM to help, and how we check each
one.

| Task | Check |
|---|---|
| Summarize a proposal for its card | word limit + LLM rubric |
| Classify into the decision's categories | exact label + rubric |
| Merge two proposals? | exact yes / no / insufficient + rubric |

# The pieces

Almost everything is configuration. The only real code is four small
scripts.

![](presentations/diagrams/pieces.svg)

# One run

What happens when you type `just eval`.

![](presentations/diagrams/run.svg)

# One fixed judge

![](presentations/diagrams/judge.svg)

- Every model's answers get graded by the same judge, so when a score moves,
  it's the model that moved.
- The judge is an open model — the labs we're comparing don't get to grade
  their own homework. Except GLM, which does. More on that later.

# Real data pipeline

![](presentations/diagrams/data.svg)

| Dataset | Who made the gold label |
|---|---|
| Cambridge PB | city staff |
| Engaged CA, state employees | an AI |
| Engaged CA, LA Fires | an AI |

Hold on to that last column — it comes back.

# Status: it runs

I ran GLM-5.3 Flash over the suite this morning:

- 11 cases, 9 passed, 2 failed, 28 seconds, about a cent
- both failures were the model leaking its reasoning past the 90-word
  limit — a formatting problem, not a bad summary

So the plumbing works. What I'm less sure about is what the numbers mean.

# Where I'm worried {.dark}

# The samples are tiny

- 11 hand-written cases; about 60 with the generated ones
- each case runs once, and re-runs come from cache
- so 9/11 versus 10/11 is... one case. No error bars anywhere.

A full run costs about $3. Repeating everything ten times is lunch money —
the problem is design, not budget.

# Nobody has checked the judge

- we've never measured whether the judge agrees with a human
- there's one judge and no second opinion
- and in some rows, GLM is grading its own answers

# The gold labels are shaky

- I wrote the hand-written cases — and I wrote the prompt
- the LA Fires and state-employee "gold" labels were made by another AI
- and for merges, nobody has written down what should merge. The labels
  are my guesses.

# A fail doesn't tell you much

```
 fail = bad formatting  OR  bad answer     (same bit)
```

- this morning's two fails were formatting, not summarization
- and there's no floor to stand on: what would always-guess-"no" score?
  What would a person score? No idea.

# What I'd love your take on

1. How many cases, and how many repeats, before a gap between two models
   actually means something?
2. What's the cheapest honest way to check the judge?
3. If we want real merge labels, what would you do — written criteria
   first, two annotators, agreement stats?
4. Should we parse the answer first and score format separately from
   ability?
5. How do we keep tuning the prompt without quietly overfitting the suite?
6. Are similarity metrics like BERTScore worth adding, or noise?

If we only get to two of these: 1 and 2. Everything else sits on top of
trustworthy scores.

# Thanks!
