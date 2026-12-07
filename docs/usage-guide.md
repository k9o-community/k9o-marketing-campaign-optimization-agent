# Marketing Campaign Optimization Agent: usage guide

Tasks in the order an integrator and an operator do them. The first task ends in a proposal you can see; the rest build on it. For field details see [api-reference.md](api-reference.md). For limits and stored data see [README.md](README.md).

The agent proposes; it does not act on an ad account. Every result is a proposal for an admin to approve in the platform approval queue, and you apply an approved action yourself.

Every snippet uses these placeholders. Fill them before you run a snippet:

| Placeholder | Meaning |
|---|---|
| `<gateway-url>` | The base address of your Kilimanjaro gateway. |
| `<project-slug>` | The slug of the project the extension is installed in. |
| `K9O_OPERATOR_TOKEN` | Environment variable that holds an operator token. Never write the token into a file. |
| `<run-id>` | The `run_id` returned by an analysis call. |

Operators reach this extension only through the extension forwarder, signed in with a Console or CLI session. A personal access token is refused.

## Tasks

0. [Create the collections](#create-the-collections)
1. [Send the first campaign and read the proposal](#1-send-the-first-campaign-and-read-the-proposal)
2. [Approve a proposal](#2-approve-a-proposal)
3. [Read recommendations back](#3-read-recommendations-back)
4. [Decide an A/B test](#4-decide-an-ab-test)
5. [Read A/B decisions back](#5-read-ab-decisions-back)
6. [Erase a campaign's or an experiment's records](#6-erase-a-campaigns-or-an-experiments-records)
7. [Change what the agent is told](#7-change-what-the-agent-is-told)
8. [Send metrics to the intake and switch on the daily A/B check](#8-send-metrics-to-the-intake-and-switch-on-the-daily-ab-check)

## Create the collections

Reader: operator.

**Goal.** Make the two collections the agent uses exist before the first call. The extension does not create collections; an operator does.

**Steps.**

1. In the Console, open Data > Collections.
2. Create `campaign_actions`. It holds approved campaign recommendations (tasks 1 to 3 and 6).
3. Create `ab_test_decisions`. It holds approved A/B decisions (tasks 4, 5 and 6).
4. Create `campaign_metrics_intake` if you will use task 8. It holds the numbers you send to the intake.

The extension holds `propose`, `read` and `delete` grants on the first two and `write`, `read` and `delete` on the intake, and no others.

**Check.** The collections are listed in Data > Collections. A call to a route whose collection does not exist answers 409 `COLLECTION_MISSING` and the body's `collection` names the one to create.

## 1. Send the first campaign and read the proposal

Reader: integrator.

**Goal.** Send one campaign's metrics and see the suggested action as a queued proposal.

**Before you start.**

- The extension is installed in the project.
- You hold an operator token with the `PROJECT_EDITOR` role or higher, in `K9O_OPERATOR_TOKEN`.
- An admin of the project can approve the result in the platform approval queue (task 2).

**Steps.**

1. Call `POST /analysis/run` with `Authorization: Bearer <operator-token>` and the metrics as a JSON body. All of these fields are required: `campaign_id`, `platform` (a label of 1 to 32 lowercase letters, digits or hyphens, such as `ads-1`), `window`, `impressions`, `clicks`, `conversions`, `spend_major_units`, `budget_major_units`, `currency`, `ctr`, `cpa`, `conversion_rate` and `segment_breakdown` (which may be empty). Field rules are in the [reference](api-reference.md#post-analysisrun).
2. Read the response. On HTTP 200 it carries `run_id` (a generated UUID), `campaign_id`, `status`, `suggested_action`, `confidence` (0 to 1), `estimated_impact`, `segment_shifts` and `rationale`. The action comes from the model and differs between calls.
3. Keep the `run_id`. You use it in tasks 2 and 3.

**Check.** The response has `status: "queued"`. The `campaign_actions` collection holds nothing yet; `GET /analysis/<run-id>` answers 404 until the proposal is approved.

**When it goes wrong.**

- 400 `K9O_VALIDATION_ERROR`: the message names the field, for example `ctr must be a number from 0 to 1`.
- 422 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_MODEL_OUTPUT_INVALID` or 502 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INFERENCE_FAILED`: the model answered with something unusable, or the call failed. Nothing was proposed. Send the metrics again.

Every failure returns the envelope `{ "ok": false, "error", "code" }`; the [reference](api-reference.md#6-errors) lists each code.

**Next.** [Approve a proposal](#2-approve-a-proposal).

## 2. Approve a proposal

Reader: operator, admin.

**Goal.** Turn the queued proposal into a stored recommendation.

**Before you start.** A proposal from task 1 or task 4. An admin of the project approves it in the platform approval queue.

**Steps.**

1. Open the project's Approvals in the Console.
2. Open the proposal for the `campaign_actions` collection. It carries `run_id`, `campaign_id`, `platform`, `window`, `action`, `confidence`, `estimated_impact`, `segment_shifts`, `rationale`, `action_model` and `action_at`.
3. Approve it, or reject it. The approval is a person's decision; the agent never approves.
4. Apply the action in your ad platform yourself. The agent does not.

**Check.** After approval, `GET /analysis/<run-id>` answers 200 (task 3). After a rejection it keeps answering 404.

**When it goes wrong.**

- The proposal is not in Approvals: the call did not answer 200. A 502 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_WRITE_FAILED` means no proposal was made; send the request again after checking that the collection exists and the extension holds its grants.

**Next.** [Read recommendations back](#3-read-recommendations-back).

## 3. Read recommendations back

Reader: integrator.

**Goal.** Read one approved run, then list a campaign's recommendations.

**Before you start.** At least one approved recommendation. An operator token with the `PROJECT_VIEWER` role or higher.

**Steps.**

1. Set `run_id` in `snippets/illustrative/read-an-analysis-run.sh` (curl twin: `snippets/illustrative/read-an-analysis-run.sh`) and run it.

Illustrative: shows the shape of the call. Replace the placeholders for your project.
```sh
#!/usr/bin/env bash
# Read one approved analysis run. Needs the PROJECT_VIEWER role.
set -euo pipefail
gateway_url="<gateway-url>"
project_slug="<project-slug>"
run_id="<run-id>"
: "${K9O_OPERATOR_TOKEN:?Set K9O_OPERATOR_TOKEN to an operator token.}"

curl --silent --show-error --write-out '\nHTTP %{http_code}\n' \
  --request GET \
  --header "Authorization: Bearer ${K9O_OPERATOR_TOKEN}" \
  "${gateway_url}/@${project_slug}/extensions/marketing-campaign-optimization-agent/api/analysis/${run_id}"
```

The agent answers HTTP 200 with the stored record. Its fields are in the [reference](api-reference.md#get-analysisrun_id).

2. Run `snippets/illustrative/list-recommendations.sh` (curl twin: `snippets/illustrative/list-recommendations.sh`). It lists up to 10 approved recommendations of one campaign with one action, newest first. The filters `campaign_id` and `action` are optional. Without `limit` you get 50; the largest value is 500.

Illustrative: shows the shape of the call. Replace the placeholders for your project.
```sh
#!/usr/bin/env bash
# List approved recommendations, newest first. Needs the PROJECT_VIEWER role.
set -euo pipefail
gateway_url="<gateway-url>"
project_slug="<project-slug>"
campaign_id="cmp-spring-sale"
: "${K9O_OPERATOR_TOKEN:?Set K9O_OPERATOR_TOKEN to an operator token.}"

curl --silent --show-error --write-out '\nHTTP %{http_code}\n' \
  --request GET \
  --header "Authorization: Bearer ${K9O_OPERATOR_TOKEN}" \
  "${gateway_url}/@${project_slug}/extensions/marketing-campaign-optimization-agent/api/recommendations?campaign_id=${campaign_id}&action=reallocate_segment&limit=10"
```

The agent answers HTTP 200 with `items`, each shaped like the record above ([reference](api-reference.md#get-recommendations)).

**Check.** Each record is one that an admin approved. A campaign with no approved record has `items: []`.

**When it goes wrong.**

- 404 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_RUN_NOT_FOUND`: the id is wrong, or the proposal is not approved yet.

- 400 `K9O_VALIDATION_ERROR` with `limit must be an integer from 1 to 500` or `action must be one of ...`: fix the query.
- 502 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_READ_FAILED`: the collection read failed. Call again.

**Next.** [Decide an A/B test](#4-decide-an-ab-test).

## 4. Decide an A/B test

Reader: integrator.

**Goal.** Send an experiment's variant figures and get a decision (`declared`, `running` or `inconclusive`) as a queued proposal.

**Before you start.** An operator token with the `PROJECT_EDITOR` role or higher. Each variant's impressions and conversions for the same window.

**Steps.**

1. Run `snippets/illustrative/decide-an-ab-test.sh` (curl twin: `snippets/illustrative/decide-an-ab-test.sh`). Send 2 to 10 variants with unique `variant_id` values. `campaign_id` is optional; when you send it, the campaign erase route also removes this decision.

Illustrative: shows the shape of the call. Replace the placeholders for your project.
```sh
#!/usr/bin/env bash
# Compare an experiment's variants and queue a decision for approval. Needs the PROJECT_EDITOR role.
set -euo pipefail
gateway_url="<gateway-url>"
project_slug="<project-slug>"
: "${K9O_OPERATOR_TOKEN:?Set K9O_OPERATOR_TOKEN to an operator token.}"

curl --silent --show-error --write-out '\nHTTP %{http_code}\n' \
  --request POST \
  --header "Authorization: Bearer ${K9O_OPERATOR_TOKEN}" \
  --header "Content-Type: application/json" \
  --data '{
  "experiment_id": "exp-headline",
  "campaign_id": "cmp-spring-sale",
  "window": "last_14_days",
  "variants": [
    {
      "variant_id": "A",
      "impressions": 4000,
      "conversions": 120,
      "spend_major_units": 480
    },
    {
      "variant_id": "B",
      "impressions": 4000,
      "conversions": 168,
      "spend_major_units": 480
    }
  ]
}' \
  "${gateway_url}/@${project_slug}/extensions/marketing-campaign-optimization-agent/api/ab-tests/decisions"
```

2. Read the response. The agent answers HTTP 200 with `decision_id`, `experiment_id`, `campaign_id` (when you sent one), `proposal_status`, `status`, `winner_variant` (only when `declared`), `confidence`, `rationale` and `guard_note` (only when the check changed the model's answer) ([reference](api-reference.md#post-ab-testsdecisions)). `confidence` is computed in code. `proposal_status: "queued"` means the decision waits for an admin to approve it in the platform approval queue.
3. When the numbers do not support what the model said, the code changes the status and adds a `guard_note`. A variant with under 500 impressions, or fewer than 20 conversions across the experiment, gives `running`. A winner the data does not support at the confidence target (0.95 unless raised) gives `inconclusive`. The full rules are in [README "How an A/B decision is made"](README.md#how-an-ab-decision-is-made). The rationale is the model's text and can disagree with the checked status; read `status` and `guard_note` first.

4. Approve the decision in Approvals, as in task 2. It is a proposal for the `ab_test_decisions` collection.

**Check.** `proposal_status` is `queued`. Reading the decision (task 5) answers 404 until it is approved.

**When it goes wrong.**

- 412 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_NO_PERFORMANCE_DATA`: `variants` is empty, or no variant has an impression.

- 400 `K9O_VALIDATION_ERROR`: the message names the variant and field, for example `variants[0].conversions must not exceed impressions`, `variants[1].variant_id must be unique within the experiment` or `variants must name at least two variants to compare`.
- 422 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_MODEL_OUTPUT_INVALID`, 502 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INFERENCE_FAILED` or 502 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_WRITE_FAILED`: nothing was proposed. Send again.

**Next.** [Read A/B decisions back](#5-read-ab-decisions-back).

## 5. Read A/B decisions back

Reader: integrator.

**Goal.** Read an experiment's newest approved decision, and list decisions.

**Before you start.** At least one approved decision. An operator token with the `PROJECT_VIEWER` role or higher.

**Steps.**

1. Run `snippets/illustrative/read-an-ab-decision.sh` (curl twin: `snippets/illustrative/read-an-ab-decision.sh`).

Illustrative: shows the shape of the call. Replace the placeholders for your project.
```sh
#!/usr/bin/env bash
# Read the newest approved decision of one experiment. Needs the PROJECT_VIEWER role.
set -euo pipefail
gateway_url="<gateway-url>"
project_slug="<project-slug>"
experiment_id="exp-headline"
: "${K9O_OPERATOR_TOKEN:?Set K9O_OPERATOR_TOKEN to an operator token.}"

curl --silent --show-error --write-out '\nHTTP %{http_code}\n' \
  --request GET \
  --header "Authorization: Bearer ${K9O_OPERATOR_TOKEN}" \
  "${gateway_url}/@${project_slug}/extensions/marketing-campaign-optimization-agent/api/ab-tests/decisions/${experiment_id}"
```

The agent answers HTTP 200 with the newest approved decision of the experiment. Its fields are in the [reference](api-reference.md#get-ab-testsdecisionsexperiment_id).

2. Run `snippets/illustrative/list-ab-decisions.sh` (curl twin: `snippets/illustrative/list-ab-decisions.sh`). It reads a page of one decision, newest first (`limit=1`; the default page is 50 and the largest 500). The filters `status`, `experiment_id` and `campaign_id` are optional. When more records match than one page holds, the response has `next_cursor`; send it back as `cursor` to read the next page.

Illustrative: shows the shape of the call. Replace the placeholders for your project.
```sh
#!/usr/bin/env bash
# List approved A/B decisions, newest first, one page of one. Needs the PROJECT_VIEWER role.
set -euo pipefail
gateway_url="<gateway-url>"
project_slug="<project-slug>"
: "${K9O_OPERATOR_TOKEN:?Set K9O_OPERATOR_TOKEN to an operator token.}"

curl --silent --show-error --write-out '\nHTTP %{http_code}\n' \
  --request GET \
  --header "Authorization: Bearer ${K9O_OPERATOR_TOKEN}" \
  "${gateway_url}/@${project_slug}/extensions/marketing-campaign-optimization-agent/api/ab-tests/decisions?limit=1"
```

The agent answers HTTP 200 with `items` shaped like the record above, and `next_cursor` only when another page exists ([reference](api-reference.md#get-ab-testsdecisions)).

**Check.** `status` is one of `running`, `declared` and `inconclusive`. `winner_variant` is present only when `declared`.

**When it goes wrong.**

- 404 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_AB_EXPERIMENT_NOT_FOUND`: no approved decision exists for the experiment. Approve the proposal, or check the id.
- 400 `K9O_VALIDATION_ERROR` with `status must be one of running, declared, inconclusive` or `cursor must be the next_cursor of a previous page`: fix the query.
- 502 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_READ_FAILED`: the read failed. Call again.

**Next.** [Erase a campaign's or an experiment's records](#6-erase-a-campaigns-or-an-experiments-records).

## 6. Erase a campaign's or an experiment's records

Reader: operator.

**Goal.** Delete approved records to answer an erasure request: every recommendation and A/B decision of a campaign, or every decision of an experiment.

**Before you start.** An operator token with the `PROJECT_ADMIN` role. You know the `campaign_id` or `experiment_id` you sent.

**Steps.**

1. To erase a campaign, run `snippets/illustrative/erase-a-campaign.sh` (curl twin: `snippets/illustrative/erase-a-campaign.sh`). It deletes the campaign's recommendations and every A/B decision that carries the same `campaign_id`.

Illustrative: shows the shape of the call. Replace the placeholders for your project.
```sh
#!/usr/bin/env bash
# Delete every approved recommendation and A/B decision of one campaign. Needs the PROJECT_ADMIN role.
set -euo pipefail
gateway_url="<gateway-url>"
project_slug="<project-slug>"
campaign_id="cmp-spring-sale"
: "${K9O_OPERATOR_TOKEN:?Set K9O_OPERATOR_TOKEN to an operator token.}"

curl --silent --show-error --write-out '\nHTTP %{http_code}\n' \
  --request DELETE \
  --header "Authorization: Bearer ${K9O_OPERATOR_TOKEN}" \
  "${gateway_url}/@${project_slug}/extensions/marketing-campaign-optimization-agent/api/campaigns/${campaign_id}/recommendations"
```

The agent answers HTTP 200 with `campaign_id` and `deleted`, the number of records it deleted from both collections together.

2. To erase one experiment, run `snippets/illustrative/erase-an-experiment.sh` (curl twin: `snippets/illustrative/erase-an-experiment.sh`). It deletes the experiment's approved decisions only.

Illustrative: shows the shape of the call. Replace the placeholders for your project.
```sh
#!/usr/bin/env bash
# Delete every approved decision of one experiment. Needs the PROJECT_ADMIN role.
set -euo pipefail
gateway_url="<gateway-url>"
project_slug="<project-slug>"
experiment_id="exp-headline"
: "${K9O_OPERATOR_TOKEN:?Set K9O_OPERATOR_TOKEN to an operator token.}"

curl --silent --show-error --write-out '\nHTTP %{http_code}\n' \
  --request DELETE \
  --header "Authorization: Bearer ${K9O_OPERATOR_TOKEN}" \
  "${gateway_url}/@${project_slug}/extensions/marketing-campaign-optimization-agent/api/ab-tests/decisions/${experiment_id}"
```

The agent answers HTTP 200 with `experiment_id` and `deleted`.

3. Reject any proposal for the same campaign or experiment that is still waiting in Approvals. The erase routes do not reach a proposal that is not approved.

**Check.** The list routes (tasks 3 and 5) return no item for the id. A second erase call answers `deleted: 0`.

**When it goes wrong.**

- 409 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_ERASE_QUEUED`: a project approval policy queued the delete instead of applying it. The erasure is not complete. Approve the queued change in Approvals, or lift the policy, and call again.
- 502 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_ERASE_FAILED`: a delete failed. Call again; records already deleted stay deleted. One call removes at most 5,000 records per collection.

**Next.** [Send the first campaign and read the proposal](#1-send-the-first-campaign-and-read-the-proposal) for the next campaign.

## 7. Change what the agent is told

Reader: integrator.

**Goal.** Decide what the model sees about a campaign or an experiment.

**Before you start.** Task 1 or task 4 works.

**Steps.**

1. Know what the model reads. For an analysis: `campaign_id`, `platform`, `window`, budget and spend (with the percentage spent), `currency`, impressions, clicks, conversions, CTR, conversion rate, CPA and every segment. For an A/B decision: `experiment_id`, `campaign_id`, `window`, each variant's figures, the computed conversion rates and the computed confidence.
2. To change what the agent weighs, change what you send: a longer or shorter `window` label, other segments, other variants. Send complete segment lists; the agent does not check that a shift names a segment you sent.
3. Send numbers that agree with each other. The agent does not check that `ctr` matches `clicks` over `impressions`.

The agent has no setting for the instructions it gives the model, apart from the list of actions an admin enables (`recommendation_types_enabled`), and no way to name a model in the request. The model is the install setting `default_inference_model` (`phi-3-mini` unless an admin changes it), which must be on `inference_models_allowlist`. The A/B decision minimums (500 impressions per variant, 20 conversions) are fixed in the extension; the confidence a winner needs is 0.95 unless an admin raises `ab_confidence_target_pct` (95 to 99). A call is refused with 503 when an install setting cannot be read or is not valid, and with 409 when the default model is not allowed or no action is enabled; nothing is sent to the model then.

**Check.** Send the same campaign with and without the change and compare `suggested_action` and `rationale`.

**When it goes wrong.**

- The agent keeps answering `no_change`: the model prefers `no_change` when signals are weak or the window is short. Send a longer window or more segment detail.

**Next.** [Read recommendations back](#3-read-recommendations-back).

## 8. Send metrics to the intake and switch on the daily A/B check

Reader: operator and project admin.

**Goal.** Have the agent check your A/B experiments once a day from numbers you keep in its intake, and propose a decision for an admin to approve. No model is called.

**Before you start.** `campaign_metrics_intake` and `ab_test_decisions` exist (Create the collections). You hold `PROJECT_EDITOR` to send metrics and a project admin turns on the setting.

**Steps.**

1. Send an experiment's numbers with `PUT /intake/metrics` and `kind` set to `ab_test` (`snippets/illustrative/put-intake-metrics.sh`, curl twin `put-intake-metrics.sh`). Send ids and counts only: a `label` anywhere answers 400. Send the same experiment and window again to replace its numbers with newer ones. A `campaign` record has the fields of task 1 without segment labels; it is stored and deleted when old, and nothing reads it in this version.
2. A project admin opens the extension's install settings and turns on `scheduled_analysis_enabled` (off by default; the change needs a fresh step-up). Optionally set `max_ab_decisions_per_run` (1 to 50, default 10) and `ab_confidence_target_pct` (95 to 99, default 95).
3. Wait for 06:30 UTC. For each A/B record stored within the last 48 hours the check proposes a decision under a fixed id. Approve it as in task 2.
4. Read the approved decision with task 5. A decision from the daily check has `decision_model` `deterministic-guard`.

**Check.** The decision appears in Approvals after the next 06:30 UTC run. The same numbers sent again do not produce a second approved decision: the run skips numbers that already have one.

**When it goes wrong.**

- Nothing appears: the setting is off or cannot be read (the run answers `skipped`), the record is more than 48 hours old, or the variants are under 500 impressions each, which is stored as a `running` decision.
- 429 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INTAKE_FULL`: the intake holds 500 records. The daily check deletes records older than 48 hours; you can also erase an experiment (task 6).
- 400 naming `label`: remove the label from the body.
- The same numbers appear as two proposals: a proposal waiting for approval cannot be read back, so a later run can propose the same numbers again within the 48 hours. Approve one and reject the other.
