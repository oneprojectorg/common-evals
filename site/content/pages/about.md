Title: About
Slug: about

This site publishes the results of the [Common Evals](https://github.com/oneprojectorg/common-evals)
Promptfoo suite. The suite tests models on the assistant tasks of Common, One
Project's platform for participatory decision-making: proposal summarization,
classification into a decision's categories, and merge notes for duplicate
proposals.

Each run evaluates a set of models on the same cases. One fixed grader model
scores every rubric assertion, so a score difference means that the models
differ, not the judges. The grader of each run is on its page.

A case passes when every assertion passes. The assertions are exact-match
checks (for example, the expected category label) and rubric checks that the
grader scores. The mean score is the mean of all assertion scores, from 0 to 1.

Sometimes the grader gives no usable verdict: it returns nothing, echoes its
reply format, or returns text that cannot be parsed. A result whose only
failed checks are such grader errors is marked "not graded". It is left out
of the pass rate and the mean score, because it says nothing about the answer.

## How a run gets here

1. `just publish` runs the model matrix, saves the run under `runs/`, and then
   commits and pushes it.
2. A push to `main` starts the Pages workflow. The workflow builds this site
   with Pelican and deploys it.
