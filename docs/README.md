# Marketing Campaign Optimization Agent

The Marketing Campaign Optimization Agent reads one paid-marketing campaign's performance metrics that you send in a request, asks a language model for the next optimization action (for example `reallocate_segment` or `pause_campaign`), and queues the result as a proposal that an admin approves in the platform approval queue. It also compares the variants of an A/B test and proposes a decision, with a statistical check in code that has the last word. An operator can also store numbers in the agent's intake, and once a day, when an admin has turned it on, the agent works out A/B decisions from them in code, with no model, and proposes them. It reads numbers you send and writes proposals; it never touches an ad account.

This page is for evaluators and integrators. Operators also need [api-reference.md](api-reference.md) and section [5. Troubleshooting](#5-troubleshooting).

## Contents

1. [Quick start](#1-quick-start)
2. [What it does and does not do](#2-what-it-does-and-does-not-do)
3. [Requirements](#3-requirements)
4. [Install and configure](#4-install-and-configure)
5. [Troubleshooting](#5-troubleshooting)
6. [What it stores and where it sends data](#6-what-it-stores-and-where-it-sends-data)
7. [Limits](#7-limits)
8. [Placeholders](#8-placeholders)
9. [Where to go next](#9-where-to-go-next)

## 1. Quick start

You need these in place before you call a route:

- The extension is installed and enabled in the project (section 4).
- You hold an operator token with the `PROJECT_EDITOR` role or higher for the project.
- An admin of the project is available to approve proposals in the platform approval queue. Nothing is stored until one approves.
- The documents collections `campaign_actions` and `ab_test_decisions` exist in the project and the extension holds their grants (section 3).
- You have filled the placeholders in section 8: `<gateway-url>`, `<project-slug>` and the operator token.

The first route you call is `POST /analysis/run`. All of these fields are required: `campaign_id`, `platform` (a label of 1 to 32 lowercase letters, digits or hyphens, such as `ads-1`), `window`, `impressions`, `clicks`, `conversions`, `spend_major_units`, `budget_major_units`, `currency`, `ctr`, `cpa`, `conversion_rate` and `segment_breakdown` (an array that may be empty). The response carries `run_id`, `status: "queued"` and the model's suggested action; `GET /analysis/{run_id}` answers 404 until an admin approves the proposal in the platform approval queue. Fields, limits and errors are in [api-reference.md](api-reference.md#post-analysisrun). The first task in [usage-guide.md](usage-guide.md#1-send-the-first-campaign-and-read-the-proposal) walks through it.

Set `K9O_GATEWAY_URL`, `K9O_PROJECT_SLUG` and `K9O_OPERATOR_TOKEN` ([Placeholders](#8-placeholders)), then make the first call:

Illustrative: shows the shape of the call. Replace the placeholders for your project.

```sh
#!/usr/bin/env bash
# Analyse one campaign's metrics and queue the recommended action for approval. Needs the PROJECT_EDITOR role.
set -euo pipefail
gateway_url="<gateway-url>"
project_slug="<project-slug>"
: "${K9O_OPERATOR_TOKEN:?Set K9O_OPERATOR_TOKEN to an operator token.}"

curl --silent --show-error --write-out '\nHTTP %{http_code}\n' \
  --request POST \
  --header "Authorization: Bearer ${K9O_OPERATOR_TOKEN}" \
  --header "Content-Type: application/json" \
  --data '{
  "campaign_id": "cmp-spring-sale",
  "platform": "ads-1",
  "window": "last_7_days",
  "impressions": 120000,
  "clicks": 3600,
  "conversions": 180,
  "spend_major_units": 2400,
  "budget_major_units": 3000,
  "currency": "USD",
  "ctr": 0.03,
  "cpa": 13.33,
  "conversion_rate": 0.05,
  "segment_breakdown": [
    {
      "segment_id": "seg-25-34",
      "label": "Age 25 to 34",
      "impressions": 40000,
      "conversions": 90,
      "spend": 700
    },
    {
      "segment_id": "seg-55-plus",
      "label": "Age 55 and over",
      "impressions": 50000,
      "conversions": 30,
      "spend": 1100
    }
  ]
}' \
  "${gateway_url}/@${project_slug}/extensions/marketing-campaign-optimization-agent/api/analysis/run"
```

Next: the [usage guide](usage-guide.md) and the [snippets](snippets/).

## 2. What it does and does not do

It does:

- Analyse one campaign per call and return: `suggested_action` (`increase_budget`, `decrease_budget`, `pause_campaign`, `reallocate_segment`, `duplicate_campaign` or `no_change`), `confidence` (0 to 1), `estimated_impact` (`low`, `medium` or `high`), `segment_shifts` (a list of `{ segment_id, direction }` where direction is `add`, `remove`, `increase` or `decrease`) and a rationale of at most 600 characters.
- Compare 2 to 10 variants of an A/B test and return a decision: `declared` (with a winner), `running` or `inconclusive`, with a confidence computed in code.
- Queue every analysis and every decision as a proposal. Nothing is written to a collection until an admin approves the proposal in the platform approval queue.
- Read approved records back: one run, a filtered list of recommendations, one experiment's decision, a list of decisions.
- Delete approved records for an erasure request, by campaign or by experiment. The erase routes also delete that campaign's or experiment's intake records.
- Store one campaign's or one A/B experiment's numbers in its own intake (`PUT /intake/metrics`): ids and counts only, a `label` is refused.
- Once a day at 06:30 UTC, when an admin has turned it on (`scheduled_analysis_enabled`, off by default), propose a decision for each A/B experiment stored in the intake within the last 48 hours, worked out in code with no model call, and delete intake records stored more than 48 hours earlier (section 4).
- Use the model the install setting `default_inference_model` names (`phi-3-mini` unless an admin changes it). The model is never read from the request.

It does not:

- Fetch metrics. The metrics are the request body. The agent does not call any ad service, read your collections or accept webhooks. `platform` is a label.
- Run on a schedule, except the one daily A/B check in section 4. The daily check calls no model, sends no message and reads only the agent's own intake and decisions. Campaign records in the intake are stored and aged out; nothing reads them in this version.
- Change an ad account. A recommendation is a record: it holds an action name and segment shifts, no amount, no target budget and no account id. Nothing pauses, duplicates or re-budgets a campaign for you, and an A/B decision never pauses a losing variant.
- Check that your numbers agree with each other (for example `clicks` against `impressions`, or `ctr` against `clicks`), or that a `segment_id` in a shift is one you sent.
- Approve anything itself. Every recommendation and decision is a proposal; an admin approves it in the platform approval queue.
- Show a Console page. The agent has no Console surface; you call its routes and approve its proposals in the Console's Approvals.
- Send notifications. The daily check tries to emit one audit event with its counts; the response says whether the platform accepted it, and this page makes no claim that an event is written on every run.
- Show a proposal before approval. The read routes return approved records only.
- Delete a proposal that is still waiting. The erase routes remove approved records; a waiting proposal goes away when a checker rejects it.

### How an A/B decision is made

`POST /ab-tests/decisions` takes each variant's impressions and conversions. The agent computes, in code, the conversion rate of each variant and a confidence that the two best variants differ (a two-sided two-proportion test, as a number from 0 to 1). It tells the model those figures and asks for `declared`, `running` or `inconclusive`. Then the code applies these rules to whatever the model answered:

| Condition | Stored decision |
|---|---|
| A variant has under 500 impressions, or all variants together have under 20 conversions | `running`, with a `guard_note`. A model answer of `running` carries no note. |
| The model declared a winner that is not the variant with the best conversion rate (ties go to the lower variant id) | `inconclusive`, with a `guard_note`. |
| The model declared the best variant and the confidence is under the target (0.95 unless `ab_confidence_target_pct` is raised) | `inconclusive`, with a `guard_note`. |
| The model declared the best variant and the confidence is at or above the target | `declared`, with `winner_variant`. |
| The model answered `running` or `inconclusive` with enough data | The model's answer. |

The `confidence` in the response and in the stored record is the computed one; the model does not supply it.

#### The daily A/B check

When an admin turns on `scheduled_analysis_enabled`, the platform's scheduler calls `POST /schedules/daily-analysis` once a day at 06:30 UTC. The route takes no operator token; any other caller is refused with 403. The setting is read first on every run: off answers `{ "skipped": "disabled" }`, unreadable answers `{ "skipped": "settings_unavailable" }`, and neither reads, deletes or proposes anything.

When it is on, the run:

1. Reads the intake in pages of 200, at most 5 pages and within 20 seconds.
2. Deletes intake records stored more than 48 hours ago. The check is the only thing that removes records by age; while it is off, stored records stay until a re-send replaces them or an erase route deletes them.
3. For each A/B record stored within the last 48 hours, oldest first, works out a decision in code: under 500 impressions on a variant or under 20 conversions in all is `running`; enough data and a confidence at or above the target (0.95 unless `ab_confidence_target_pct` is raised) is `declared` with the best variant; otherwise `inconclusive`. The rationale is a fixed sentence built from the numbers. No model is called.
4. Proposes each decision through Maker-Checker into `ab_test_decisions` under a fixed id, `sched-` and 32 hex characters of a hash of the record's numbers (the same value is stored as `decision_id`). The same numbers always give the same id, and a run skips numbers that already have an approved decision. At most `max_ab_decisions_per_run` proposals are made per run, and never more than 50. The response's `stopped` names the bound that ended a run early: `page_cap`, `time_budget`, `proposal_cap` or `delete_queued`.

A proposal that is waiting for its approver cannot be read back, so the same numbers can be proposed again on the next run, up to the 48 hours the record is kept, until the first proposal is approved. Approving one of them records the decision; the check never approves anything itself.

The run tries to emit one audit event with its counts (no ids and no numbers from your records). The response carries `audit: "emitted"` or `audit: "failed"`; a failed attempt does not undo the run.

### Approving a proposal

A proposal is one document for the `campaign_actions` collection (an analysis) or the `ab_test_decisions` collection (an A/B decision). An admin opens the project's Approvals in the Console and approves or rejects it. On approval the document is written and the read routes return it. On rejection nothing is written.

### Routes at a glance

Every route is under `<gateway-url>/@<project-slug>/extensions/marketing-campaign-optimization-agent/api`.

| Route | Role | Does |
|---|---|---|
| `POST /analysis/run` | `PROJECT_EDITOR` | Analyse one campaign and queue a recommendation. |
| `GET /analysis/{run_id}` | `PROJECT_VIEWER` | Read one approved run. |
| `GET /recommendations` | `PROJECT_VIEWER` | List approved recommendations, newest first. |
| `DELETE /campaigns/{campaign_id}/recommendations` | `PROJECT_ADMIN` | Delete a campaign's approved recommendations and A/B decisions, and its intake records. |
| `POST /ab-tests/decisions` | `PROJECT_EDITOR` | Compare variants and queue a decision. |
| `GET /ab-tests/decisions` | `PROJECT_VIEWER` | List approved decisions, newest first. |
| `GET /ab-tests/decisions/{experiment_id}` | `PROJECT_VIEWER` | Read an experiment's newest approved decision. |
| `DELETE /ab-tests/decisions/{experiment_id}` | `PROJECT_ADMIN` | Delete an experiment's approved decisions and its intake records. |
| `PUT /intake/metrics` | `PROJECT_EDITOR` | Store one campaign's or experiment's numbers for the daily check. |
| `POST /schedules/daily-analysis` | the platform's scheduler only | The daily A/B check ("The daily A/B check"). |

### Checks applied to the model's answer

An analysis answer is refused with 422 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_MODEL_OUTPUT_INVALID`, and nothing is proposed, when it is not a JSON object with: an action from the list, a `confidence` from 0 to 1, an `estimated_impact` from the list, a `segment_shifts` array whose entries each have a non-empty `segment_id` and a valid `direction`, and a non-empty `rationale`. Two rules apply across fields: `reallocate_segment` and `duplicate_campaign` need at least one shift, and `no_change` needs none.

An analysis answer that names an action outside `recommendation_types_enabled` is refused the same way.

An A/B answer is refused with the same code when it is not a JSON object with a `status` from the list and a non-empty `rationale`, or when it declares a winner that is not one of the variants you sent.

## 3. Requirements

| Need | Detail |
|---|---|
| Project | A Kilimanjaro project with the extension installed. |
| Operator token | A token for an operator of the project. The role each route needs is in ["Routes at a glance"](#routes-at-a-glance). |
| Approver | An admin of the project, who approves proposals in the platform approval queue. |
| Collections | The documents collections `campaign_actions`, `ab_test_decisions` and, for the intake and the daily check, `campaign_metrics_intake` (see [section 6](#6-what-it-stores-and-where-it-sends-data)). |
| Model | The manifest lists `phi-3-mini` (default) and `mistral-7b`. The agent asks for the model the `default_inference_model` install setting names (`phi-3-mini` unless changed) on every call. |
| Vault secrets | None. The agent holds no credentials. |
| Permissions it holds | `documents propose`, `documents read` and `documents delete` on `campaign_actions` and `ab_test_decisions`; `documents write`, `read` and `delete` on `campaign_metrics_intake` and no `write` on any other collection; `ai generate`, used with `phi-3-mini` and `mistral-7b`. |
| To run the snippets | `curl`. |

## 4. Install and configure

Install the extension from the project's extension catalogue. Seven install settings control it. A project admin changes them in the extension's install settings, and each change needs a fresh step-up. They are read fresh on every request and never from a request body.

| Setting | Type | Default | What it does |
|---|---|---|---|
| `scheduled_analysis_enabled` | on or off | off | Turns on the daily A/B check ("The daily A/B check"). While it is off, or when it cannot be read, the check does nothing: it reads nothing, deletes nothing and proposes nothing. |
| `max_ab_decisions_per_run` | whole number, 1 to 50 | 10 | The most decisions one daily check proposes. It is read only while the check is on. A value that is not a whole number from 1 to 50 stops the check until it is corrected. |
| `inference_models_allowlist` | list of `phi-3-mini`, `mistral-7b` | `phi-3-mini` | The models an analysis run or an A/B decision run may call. The default model must be on it. |
| `default_inference_model` | `phi-3-mini` or `mistral-7b` | `phi-3-mini` | The one model every analysis run and A/B decision run uses. |
| `audit_inference_execution_enabled` | on or off | off | When on, each model call tries to emit one audit event (model, outcome, tokens used; no campaign or experiment content). The platform stores no extension audit events yet, so the emit may be refused; the run is not affected and the answer carries `audit: failed`. |
| `recommendation_types_enabled` | list of the six actions | all six | The actions an analysis may name. An answer outside the list is refused. |
| `ab_confidence_target_pct` | whole number, 95 to 99 | 95 | The confidence a declared winner needs, in percent. It applies to `POST /ab-tests/decisions` and to the daily check. It cannot be set below 95. |

A setting that cannot be read, or whose value is not valid, refuses an analysis run or an A/B decision run with 503 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_SETTINGS_UNAVAILABLE`, and nothing is sent to the model. A default model that is not on the allowed list, or an empty action list for an analysis run, is refused with 409 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_SETTING_REFUSES_RUN`. The daily check calls no model, so it ignores the model, audit and action settings; an invalid `ab_confidence_target_pct` stops it (`settings_unavailable`).

The instructions the agent sends to the model are fixed in the extension, apart from the list of enabled actions. No other setting changes them.

## 5. Troubleshooting

| You see | Cause | Fix |
|---|---|---|
| 400 `K9O_VALIDATION_ERROR` | A field is missing, out of range or the wrong type; the message names the field. | Fix the field. |
| 404 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_RUN_NOT_FOUND` right after a run | The proposal is not approved yet. | Have an admin approve it in the platform approval queue, then read again. |
| 404 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_AB_EXPERIMENT_NOT_FOUND` | No approved decision for the experiment. | Approve the proposal, or check the id. |
| 412 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_NO_PERFORMANCE_DATA` | `variants` is empty, or no variant has an impression. | Send the variants' real figures. |
| 422 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_MODEL_OUTPUT_INVALID` | The model's answer failed a check in "Checks applied to the model's answer". | Send again. |
| 503 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_SETTINGS_UNAVAILABLE` | An install setting could not be read or is not valid. Nothing was sent to the model. | An admin corrects the setting, then send again. |
| 409 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_SETTING_REFUSES_RUN` | The default model is not on the allowed models, or no recommendation type is enabled. Nothing was sent to the model. | An admin corrects the settings, then send again. |
| An A/B decision is `running` or `inconclusive` with a `guard_note` | The check overrode the model ("How an A/B decision is made"). | Collect more data, then send again. |
| 502 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INFERENCE_FAILED` | The model call failed. | Send again. |
| 502 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_WRITE_FAILED` | The proposal was not made: the gateway answered anything but `pending`, or the call failed. | Check that both collections exist and the extension holds its grants, then send again. |
| 400 `K9O_VALIDATION_ERROR` from `PUT /intake/metrics`, naming `label` | A `label` was sent. The intake stores ids and counts only. | Remove the label. |
| 413 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INTAKE_TOO_LARGE` | The record is over 32 KiB. | Send fewer segments or variants. |
| 429 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INTAKE_FULL` | The intake holds 500 records and the key is new. | Wait for the daily check to delete old ones, or erase some. |
| 502 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INTAKE_FAILED` | The record was not stored. | Check that `campaign_metrics_intake` exists and the extension holds its grants, then send again. |
| The daily check answers `skipped` | `disabled`: the setting is off. `settings_unavailable`: the setting could not be read, or `max_ab_decisions_per_run` is not a whole number from 1 to 50. | Turn the setting on, or correct the value. |
| 409 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_ERASE_QUEUED` | A project approval policy queued the delete. The erasure is not complete. | Approve the queued change, or remove the policy, then call again. |
| 502 `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_ERASE_FAILED` | A delete failed part-way. | Call again. Records already deleted stay deleted. |

## 6. What it stores and where it sends data

**Stored.** Documents in two project collections, written only after approval. The extension declares no table, schema or index for either.

`campaign_actions` holds one document per analysis. The metrics you sent are not stored.

| Field | Type | Meaning |
|---|---|---|
| `run_id` | string | The `run_id`. |
| `campaign_id` | string | Your `campaign_id`. |
| `platform` | string | The label you sent. |
| `window` | string | The period label you sent. |
| `action` | string | One of the six actions. |
| `confidence` | number | 0 to 1, from the model. |
| `estimated_impact` | string | `low`, `medium` or `high`. |
| `segment_shifts` | array of `{ segment_id, direction }` | May be empty. |
| `rationale` | string | At most 600 characters. |
| `action_model` | string | The model that made it (`phi-3-mini` unless changed). |
| `action_at` | ISO 8601 timestamp | When the proposal was made. |

`campaign_metrics_intake` holds one document per record an operator sent to `PUT /intake/metrics`, under a key made from its kind, its campaign or experiment id and its window, so sending the same key again replaces the record. It stores `record_id`, `kind` (`campaign` or `ab_test`), `queued_at` (the time it was stored), `window`, the campaign or experiment id, and counts: a campaign record holds `platform`, `impressions`, `clicks`, `conversions`, `spend_major_units`, `budget_major_units`, `currency`, `ctr`, `cpa`, `conversion_rate` and `segments` (each `segment_id`, `impressions`, `conversions`, `spend`); an A/B record holds `variants` (each `variant_id`, `impressions`, `conversions` and, if sent, `spend_major_units`). The intake refuses a `label` anywhere and never stores one. This is the only collection the agent writes without a proposal, because the record is your own input kept as you sent it.

`ab_test_decisions` holds one document per decision. It keeps the variant figures you sent: `decision_id`, `experiment_id`, `campaign_id` (only when you sent one), `window`, `status`, `winner_variant` (only when declared), `confidence` (computed), `variants` (each with `variant_id`, `impressions`, `conversions` and, if sent, `spend_major_units`), `rationale`, `guard_note` (only when the check changed the answer), `decision_model`, `decided_at` and `declared_at` (only when declared). A decision from the daily check has `decision_model` `deterministic-guard` and a `decision_id` that starts with `sched-`.

The extension declares no retention period; one is declared when the platform provides the field. The daily check works on an intake record for 48 hours after it was stored and deletes older ones when it runs: that is how the check works, not a retention period for your data. Documents stay until you delete them with an erase route or by other means.

**Sent.** The daily check sends nothing to a model and calls no host. For the other routes the agent calls no host of its own. It sends one prompt per call to the gateway's AI route, which runs the model. An analysis prompt holds `campaign_id`, `platform`, `window`, budget, spend and spend percentage, `currency`, impressions, clicks, conversions, CTR, conversion rate, CPA and every segment (id, label, impressions, conversions, spend). An A/B prompt holds `experiment_id`, `campaign_id`, `window`, each variant's figures and the computed rates and confidence.

## 7. Limits

| Limit | Value |
|---|---|
| Ids (`campaign_id`, `experiment_id`, `variant_id`, `segment_id`, `run_id`) | 1 to 128 characters |
| `window` | 1 to 64 characters |
| `currency` | 1 to 8 characters |
| `impressions`, `clicks`, `conversions`, `spend_major_units`, `budget_major_units`, `cpa` | number, 0 or more |
| `ctr`, `conversion_rate` | number, 0 to 1 |
| `segment_breakdown` | at most 50 segments; `label` at most 200 characters |
| A/B `variants` | 2 to 10; `impressions` and `conversions` are integers, 0 or more, with conversions not above impressions; variant ids unique |
| Intake record | at most 32 KiB of JSON (413 otherwise) |
| Intake size | at most 500 records (429 `INTAKE_FULL` for a new key past it; a re-sent key replaces its record). The count is checked before the write, so two simultaneous first-time sends can pass 500 by one or two. |
| Daily check | pages of 200, at most 5 pages, 20 seconds, at most `max_ab_decisions_per_run` proposals (never more than 50) per run |
| List `limit` | integer, 1 to 500, default 50 |
| Records a list reads | the newest 500 that match, then pages over them |
| Records one erase call removes | up to 5,000 per collection (50 rounds of 100) |
| Model output | analysis: `maxTokens` 512, temperature 0.3; A/B: `maxTokens` 384, temperature 0.2 |

The extension sets no rate limit and no request body cap of its own.

## 8. Placeholders

Placeholders used in these pages:

| Placeholder | Meaning |
|---|---|
| `<gateway-url>` | The base address of your Kilimanjaro gateway. |
| `<project-slug>` | The slug of the project the extension is installed in. |
| `<operator-token>` | An operator token. The snippets read it from the environment variable `K9O_OPERATOR_TOKEN`. It is the access token from a Console sign-in or from CLI device login. A personal access token is refused. |
| `<run-id>` | The `run_id` returned by an analysis call. |

The snippets read these environment variables:

| Variable | Value |
|---|---|
| `K9O_GATEWAY_URL` | The value of `<gateway-url>`. |
| `K9O_PROJECT_SLUG` | The value of `<project-slug>`. |
| `K9O_OPERATOR_TOKEN` | An operator token for the project. |

## 9. Where to go next

- [usage-guide.md](usage-guide.md): analyse a campaign, approve it, read results, decide an A/B test, send metrics to the intake and switch on the daily check, erase records.
- [api-reference.md](api-reference.md): every route, collection, setting and error.
