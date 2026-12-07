# Marketing Campaign Optimization Agent: API reference

For operators and integrators. Everything the extension exposes is here. Checked against the extension's manifest, its OpenAPI file and its route code.

Every route is called at `<gateway-url>/@<project-slug>/extensions/marketing-campaign-optimization-agent/api` with the header `Authorization: Bearer <operator-token>`. Bodies are JSON. The snippets read the token from the environment variable `K9O_OPERATOR_TOKEN`.

## Contents

1. [Functions](#1-functions)
2. [Routes](#2-routes)
3. [Tables](#3-tables)
4. [Settings](#4-settings)
5. [Events the extension writes](#5-events-the-extension-writes)
6. [Errors](#6-errors)

The extension has one schedule, the daily A/B check, and no webhooks.

## 1. Functions

### `bff`

The one function the extension packages. It hosts the ten routes in section 2 and is reached only through them.

| | |
|---|---|
| Called by | the gateway, on behalf of an operator calling a route |
| Needs | the role of the route being called |
| Idempotent | no |
| Limits | none set by the extension |

## 2. Routes

Every route needs an operator token. The gateway checks the role before the function runs. Errors share one envelope: `{ "ok": false, "error": string, "code": string }`. Error messages name a field and never repeat a value you sent. A request that fails the gateway's own checks (no token, role too low) is answered by the gateway; its codes are not listed here.

A failure also carries `message` (the same text as `error`) and `context` (the other fields of the failure).

### `POST /analysis/run`

Analyses one campaign's metrics and queues the recommended action as a proposal.

| | |
|---|---|
| Called by | operator |
| Needs | `PROJECT_EDITOR`, in the project the token belongs to |
| Idempotent | no. Each call makes a new `run_id` and a new proposal. |
| Limits | 50 segments; no other cap set by the extension |

**Input** (JSON body)

| Field | Type | Required | Default | Notes |
|---|---|---|---|---|
| `campaign_id` | string | yes | | 1 to 128 characters. |
| `platform` | string | yes | | A label of 1 to 32 lowercase letters, digits or hyphens, such as `ads-1`. A label only. |
| `window` | string | yes | | 1 to 64 characters, for example `last_7_days`. |
| `impressions` | number | yes | | 0 or more. |
| `clicks` | number | yes | | 0 or more. |
| `conversions` | number | yes | | 0 or more. |
| `spend_major_units` | number | yes | | 0 or more, in major units of `currency`. |
| `budget_major_units` | number | yes | | 0 or more, in major units of `currency`. |
| `currency` | string | yes | | 1 to 8 characters. Not checked against a currency list. |
| `ctr` | number | yes | | 0 to 1. |
| `cpa` | number | yes | | 0 or more, in major units. |
| `conversion_rate` | number | yes | | 0 to 1. |
| `segment_breakdown` | array of object | yes | | At most 50 entries; may be empty. |
| `segment_breakdown[].segment_id` | string | yes | | 1 to 128 characters. |
| `segment_breakdown[].label` | string | yes | | At most 200 characters; may be empty. |
| `segment_breakdown[].impressions` | number | yes | | 0 or more. |
| `segment_breakdown[].conversions` | number | yes | | 0 or more. |
| `segment_breakdown[].spend` | number | yes | | 0 or more. |

**Output** (HTTP 200)

| Field | Type | Notes |
|---|---|---|
| `run_id` | string | UUID generated for this call. |
| `campaign_id` | string | Echo. |
| `status` | string | `queued`: the proposal waits for an admin to approve it in the platform approval queue. |
| `suggested_action` | string | `increase_budget`, `decrease_budget`, `pause_campaign`, `reallocate_segment`, `duplicate_campaign` or `no_change`. |
| `confidence` | number | 0 to 1, from the model. |
| `estimated_impact` | string | `low`, `medium` or `high`. |
| `segment_shifts` | array of object | `{ segment_id: string, direction: "add" \| "remove" \| "increase" \| "decrease" }`. At least one entry for `reallocate_segment` and `duplicate_campaign`; none for `no_change`. |
| `rationale` | string | At most 600 characters. |
| `audit` | string | `failed`, present only when `audit_inference_execution_enabled` is on and the platform refused the audit event. The run is not affected. |

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | The body is not an object, or a field fails its rule. | Fix the field the message names. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_SETTINGS_UNAVAILABLE` | 503 | An install setting could not be read or is not valid. Nothing was sent to the model. | An admin corrects the setting, then send again. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_SETTING_REFUSES_RUN` | 409 | The default model is not on the allowed models, or no recommendation type is enabled. Nothing was sent to the model. | An admin corrects the settings, then send again. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_MODEL_OUTPUT_INVALID` | 422 | The model's answer fails the checks in README "Checks applied to the model's answer". | Send again. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INFERENCE_FAILED` | 502 | The model call failed. | Send again. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_WRITE_FAILED` | 502 | The proposal was not made. | Check the collection and the extension's grants, then send again. |
| `COLLECTION_MISSING` | 409 | A collection the route uses does not exist in the project. The body names it in `collection`. | Create the collection (see the usage guide, "Create the collections"), then send again. |

**Example**: `snippets/illustrative/run-an-analysis.sh`, `snippets/illustrative/run-an-analysis.sh`.

### `GET /analysis/{run_id}`

Reads one approved analysis run.

| | |
|---|---|
| Called by | operator |
| Needs | `PROJECT_VIEWER` |
| Idempotent | yes (read only) |
| Limits | none |

**Input**

| Field | Type | Required | Default | Notes |
|---|---|---|---|---|
| `run_id` | string (path) | yes | | 1 to 128 characters. |

**Output** (HTTP 200)

| Field | Type | Notes |
|---|---|---|
| `run_id` | string | |
| `campaign_id` | string | |
| `platform` | string | |
| `window` | string | |
| `action` | string | One of the six actions. |
| `confidence` | number | |
| `estimated_impact` | string | |
| `segment_shifts` | array of object | `{ segment_id, direction }`. |
| `rationale` | string | |
| `action_model` | string | The model that made it (`phi-3-mini` unless an admin changed `default_inference_model`). |
| `action_at` | ISO 8601 timestamp | When the proposal was made. |

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | The id is empty or longer than 128 characters. | Send a valid id. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_RUN_NOT_FOUND` | 404 | No approved run has this id. | Approve the proposal, or check the id. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_READ_FAILED` | 502 | The read failed. | Call again. |
| `COLLECTION_MISSING` | 409 | A collection the route uses does not exist in the project. The body names it in `collection`. | Create the collection (see the usage guide, "Create the collections"), then send again. |

**Example**: `snippets/illustrative/read-an-analysis-run.sh`, `snippets/illustrative/read-an-analysis-run.sh`.

### `GET /recommendations`

Lists approved recommendations, newest first by `action_at`.

| | |
|---|---|
| Called by | operator |
| Needs | `PROJECT_VIEWER` |
| Idempotent | yes (read only) |
| Limits | reads the newest 500 matching records, then returns the newest `limit` of them |

**Input** (query)

| Field | Type | Required | Default | Notes |
|---|---|---|---|---|
| `campaign_id` | string | no | all | 1 to 128 characters. |
| `action` | string | no | all | One of the six actions. |
| `limit` | integer | no | 50 | 1 to 500. |

**Output** (HTTP 200)

| Field | Type | Notes |
|---|---|---|
| `items` | array of object | Each item has the fields of `GET /analysis/{run_id}`. Empty when nothing matches. |

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | `limit`, `action` or `campaign_id` fails its rule. | Fix the query. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_READ_FAILED` | 502 | The read failed. | Call again. |
| `COLLECTION_MISSING` | 409 | A collection the route uses does not exist in the project. The body names it in `collection`. | Create the collection (see the usage guide, "Create the collections"), then send again. |

**Example**: `snippets/illustrative/list-recommendations.sh`, `snippets/illustrative/list-recommendations.sh`.

### `DELETE /campaigns/{campaign_id}/recommendations`

Deletes every approved recommendation of one campaign, every approved A/B decision that carries the same campaign id, and every intake record that carries it.

| | |
|---|---|
| Called by | operator |
| Needs | `PROJECT_ADMIN` |
| Idempotent | yes. A second call deletes 0. |
| Limits | 100 records read and deleted per round, 50 rounds (5,000 records) per collection per call |

**Input**

| Field | Type | Required | Default | Notes |
|---|---|---|---|---|
| `campaign_id` | string (path) | yes | | 1 to 128 characters. |

**Output** (HTTP 200)

| Field | Type | Notes |
|---|---|---|
| `campaign_id` | string | Echo. |
| `deleted` | integer | Records deleted in this call, from all three collections together. |

Proposals that are not approved are not reached.

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | `campaign_id` is empty or too long. | Send a valid id. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_ERASE_QUEUED` | 409 | A project approval policy queued a delete. The erasure is not complete. | Approve the queued change or lift the policy, then call again. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_ERASE_FAILED` | 502 | A read or delete failed, or a collection holds more than 5,000 matching records. | Call again; deleted records stay deleted. |
| `COLLECTION_MISSING` | 409 | A collection the route uses does not exist in the project. The body names it in `collection`. | Create the collection (see the usage guide, "Create the collections"), then send again. |

**Example**: `snippets/illustrative/erase-a-campaign.sh`, `snippets/illustrative/erase-a-campaign.sh`.

### `POST /ab-tests/decisions`

Compares an experiment's variants and queues a decision as a proposal. The rules that decide the stored status are in README "How an A/B decision is made".

| | |
|---|---|
| Called by | operator |
| Needs | `PROJECT_EDITOR` |
| Idempotent | no. Each call makes a new `decision_id` and a new proposal. |
| Limits | 10 variants |

**Input** (JSON body)

| Field | Type | Required | Default | Notes |
|---|---|---|---|---|
| `experiment_id` | string | yes | | 1 to 128 characters. |
| `campaign_id` | string | no | none | 1 to 128 characters. When set, the campaign erase route also removes the decision. |
| `window` | string | yes | | 1 to 64 characters. |
| `variants` | array of object | yes | | 2 to 10 entries. An empty array answers 412. One entry answers 400. |
| `variants[].variant_id` | string | yes | | 1 to 128 characters, unique in the request. |
| `variants[].impressions` | integer | yes | | 0 or more. |
| `variants[].conversions` | integer | yes | | 0 or more, not above `impressions`. |
| `variants[].spend_major_units` | number | no | none | 0 or more. |

**Output** (HTTP 200)

| Field | Type | Notes |
|---|---|---|
| `decision_id` | string | UUID generated for this decision. |
| `experiment_id` | string | Echo. |
| `campaign_id` | string | Echo; present only when sent. |
| `proposal_status` | string | `queued`: the proposal waits for an admin to approve it in the platform approval queue. |
| `status` | string | `running`, `declared` or `inconclusive`, after the check. |
| `winner_variant` | string | Present only when `status` is `declared`. |
| `confidence` | number | 0 to 1, computed in code. |
| `rationale` | string | The model's text, at most 600 characters. |
| `guard_note` | string | Present only when the check changed the model's answer. |
| `audit` | string | `failed`, present only when `audit_inference_execution_enabled` is on and the platform refused the audit event. The decision is not affected. |

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | A field fails its rule, a `variant_id` repeats, `conversions` exceeds `impressions`, or only one variant is sent. | Fix the field the message names. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_NO_PERFORMANCE_DATA` | 412 | `variants` is empty, or no variant has an impression. | Send the variants' real figures. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_SETTINGS_UNAVAILABLE` | 503 | An install setting could not be read or is not valid. Nothing was sent to the model. | An admin corrects the setting, then send again. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_SETTING_REFUSES_RUN` | 409 | The default model is not on the allowed models. Nothing was sent to the model. | An admin corrects the settings, then send again. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_MODEL_OUTPUT_INVALID` | 422 | The model's answer fails the checks in README "Checks applied to the model's answer". | Send again. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INFERENCE_FAILED` | 502 | The model call failed. | Send again. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_WRITE_FAILED` | 502 | The proposal was not made. | Check the collection and the extension's grants, then send again. |
| `COLLECTION_MISSING` | 409 | A collection the route uses does not exist in the project. The body names it in `collection`. | Create the collection (see the usage guide, "Create the collections"), then send again. |

**Example**: `snippets/illustrative/decide-an-ab-test.sh`, `snippets/illustrative/decide-an-ab-test.sh`.

### `GET /ab-tests/decisions`

Lists approved A/B decisions, newest first by `decided_at`.

| | |
|---|---|
| Called by | operator |
| Needs | `PROJECT_VIEWER` |
| Idempotent | yes (read only) |
| Limits | pages over the newest 500 matching decisions |

**Input** (query)

| Field | Type | Required | Default | Notes |
|---|---|---|---|---|
| `status` | string | no | all | `running`, `declared` or `inconclusive`. |
| `experiment_id` | string | no | all | 1 to 128 characters. |
| `campaign_id` | string | no | all | 1 to 128 characters. |
| `limit` | integer | no | 50 | 1 to 500. |
| `cursor` | string | no | start | The `next_cursor` of the previous page (digits only). |

**Output** (HTTP 200)

| Field | Type | Notes |
|---|---|---|
| `items` | array of object | Each item has the fields of `GET /ab-tests/decisions/{experiment_id}`. |
| `next_cursor` | string | Present only when more decisions follow. |

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | A query value fails its rule, or `cursor` is not digits. | Fix the query. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_READ_FAILED` | 502 | The read failed. | Call again. |
| `COLLECTION_MISSING` | 409 | A collection the route uses does not exist in the project. The body names it in `collection`. | Create the collection (see the usage guide, "Create the collections"), then send again. |

**Example**: `snippets/illustrative/list-ab-decisions.sh`, `snippets/illustrative/list-ab-decisions.sh`.

### `GET /ab-tests/decisions/{experiment_id}`

Reads the newest approved decision of one experiment.

| | |
|---|---|
| Called by | operator |
| Needs | `PROJECT_VIEWER` |
| Idempotent | yes (read only) |
| Limits | none |

**Input**

| Field | Type | Required | Default | Notes |
|---|---|---|---|---|
| `experiment_id` | string (path) | yes | | 1 to 128 characters. |

**Output** (HTTP 200)

| Field | Type | Notes |
|---|---|---|
| `decision_id` | string | |
| `experiment_id` | string | |
| `campaign_id` | string | Present only when it was sent. |
| `window` | string | |
| `status` | string | `running`, `declared` or `inconclusive`. |
| `winner_variant` | string | Present only when `declared`. |
| `confidence` | number | Computed in code. |
| `variants` | array of object | `{ variant_id, impressions, conversions, spend_major_units? }`. |
| `rationale` | string | |
| `guard_note` | string | Present only when the check changed the model's answer. |
| `decision_model` | string | The model that made it (`phi-3-mini` unless an admin changed `default_inference_model`). |
| `decided_at` | ISO 8601 timestamp | |
| `declared_at` | ISO 8601 timestamp | Present only when `declared`. |

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | The id is empty or longer than 128 characters. | Send a valid id. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_AB_EXPERIMENT_NOT_FOUND` | 404 | No approved decision exists for the experiment. | Approve the proposal, or check the id. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_READ_FAILED` | 502 | The read failed. | Call again. |
| `COLLECTION_MISSING` | 409 | A collection the route uses does not exist in the project. The body names it in `collection`. | Create the collection (see the usage guide, "Create the collections"), then send again. |

**Example**: `snippets/illustrative/read-an-ab-decision.sh`, `snippets/illustrative/read-an-ab-decision.sh`.

### `DELETE /ab-tests/decisions/{experiment_id}`

Deletes every approved A/B decision and every intake record of one experiment.

| | |
|---|---|
| Called by | operator |
| Needs | `PROJECT_ADMIN` |
| Idempotent | yes. A second call deletes 0. |
| Limits | 100 records read and deleted per round, 50 rounds (5,000 records) per call |

**Input**

| Field | Type | Required | Default | Notes |
|---|---|---|---|---|
| `experiment_id` | string (path) | yes | | 1 to 128 characters. |

**Output** (HTTP 200)

| Field | Type | Notes |
|---|---|---|
| `experiment_id` | string | Echo. |
| `deleted` | integer | Records deleted in this call, decisions and intake records together. |

Proposals that are not approved are not reached.

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | `experiment_id` is empty or too long. | Send a valid id. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_ERASE_QUEUED` | 409 | A project approval policy queued a delete. The erasure is not complete. | Approve the queued change or lift the policy, then call again. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_ERASE_FAILED` | 502 | A read or delete failed, or the experiment has more than 5,000 decisions. | Call again; deleted records stay deleted. |
| `COLLECTION_MISSING` | 409 | A collection the route uses does not exist in the project. The body names it in `collection`. | Create the collection (see the usage guide, "Create the collections"), then send again. |

**Example**: `snippets/illustrative/erase-an-experiment.sh`, `snippets/illustrative/erase-an-experiment.sh`.

### `PUT /intake/metrics`

Stores one campaign's or one A/B experiment's numbers in the extension's own `campaign_metrics_intake` collection, for the daily check. It is the only route that writes that collection.

| | |
|---|---|
| Called by | operator |
| Needs | `PROJECT_EDITOR` |
| Idempotent | yes. The record key is `kind`, the campaign or experiment id and `window`; sending the same key again replaces the record (and its `queued_at`). |
| Limits | 32 KiB per record; 500 records per install |

**Input**: a JSON object with `kind`.

| Field | Type | Required | Notes |
|---|---|---|---|
| `kind` | string | yes | `campaign` or `ab_test`. |
| (kind `campaign`) | | | The fields of `POST /analysis/run`: `campaign_id`, `platform`, `window`, `impressions`, `clicks`, `conversions`, `spend_major_units`, `budget_major_units`, `currency`, `ctr`, `cpa`, `conversion_rate`, and `segment_breakdown` with at most 50 segments of `segment_id`, `impressions`, `conversions`, `spend`. |
| (kind `ab_test`) | | | The fields of `POST /ab-tests/decisions`: `experiment_id`, optional `campaign_id`, `window`, and 2 to 10 `variants`. |
| `label` | | refused | A `label` in the body, in a segment or in a variant answers 400. The intake stores ids and counts only. |

**Output** (HTTP 200)

| Field | Type | Notes |
|---|---|---|
| `record_id` | string | The 32-character key of the record. |
| `kind` | string | Echo. |
| `queued_at` | ISO 8601 timestamp | The server time the record was stored. |
| `replaced` | boolean | True when the key already had a record. |

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | A field breaks a rule, or a `label` was sent. | Fix the body. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INTAKE_TOO_LARGE` | 413 | The record is over 32 KiB. | Send fewer segments or variants. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INTAKE_FULL` | 429 | The intake holds 500 records and the key is new. | Wait for the daily check to delete old records, or erase some. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INTAKE_FAILED` | 502 | The record was not stored. | Send again once the cause is fixed. |
| `COLLECTION_MISSING` | 409 | `campaign_metrics_intake` does not exist in the project. | Create it, then send again. |

**Example**: `snippets/illustrative/put-intake-metrics.sh`, `snippets/illustrative/put-intake-metrics.sh`.

### `POST /schedules/daily-analysis`

The daily A/B check. The platform's scheduler calls it once a day at 06:30 UTC for the `campaign-daily-analysis` schedule with an empty body. It takes no operator token and no role; any other caller is refused with 403 before anything is read, and a request body is ignored.

It is off by default. The install setting `scheduled_analysis_enabled` (boolean, default off, an admin changes it with a fresh step-up) is read first on every run. While it is off the route answers `{ "skipped": "disabled" }`. While the setting cannot be read it answers `{ "skipped": "settings_unavailable" }`. An unreadable setting never counts as on. The install setting `ab_confidence_target_pct` (integer, 95 to 99, default 95) is the confidence a decision needs to be `declared`; it is read in the same call while the check is on, and a value outside 95 to 99 answers `{ "skipped": "settings_unavailable" }`. The install setting `max_ab_decisions_per_run` (integer, 1 to 50, default 10) is read in the same config call, only while the check is on: a missing value is 10, and a value that is present but not a whole number from 1 to 50 answers `{ "skipped": "settings_unavailable" }` with nothing read, deleted or proposed.

When on, a run reads the intake in pages of 200 (at most 5 pages, 20 seconds), deletes records stored more than 48 hours ago, and for each A/B record stored within 48 hours, oldest first, works out a decision in code and proposes it through Maker-Checker into `ab_test_decisions` under the fixed id `sched-` and the first 32 hex characters of a hash of the record's numbers. A run skips numbers that already have an approved decision under that id, and re-reads the record by its key just before proposing, skipping it if it changed or is gone. It calls no model, sends no message, never writes an intake record, approves nothing and does not change an ad account. Campaign records are stored and aged out; nothing reads them in this version.

| | |
|---|---|
| Called by | the platform's scheduler |
| Needs | no role; the caller must be the `campaign-daily-analysis` schedule |
| Idempotent | yes for the same numbers: the proposal id is fixed. A proposal still waiting for its approver cannot be read back, so the same numbers can be proposed again on a later run until it is approved or the record is 48 hours old. |
| Limits | 200 records a page, 5 pages, 20 seconds, `max_ab_decisions_per_run` proposals (never more than 50) |

**Output** (HTTP 200)

| Field | Type | Notes |
|---|---|---|
| `skipped` | string | `disabled` or `settings_unavailable`; present only when the run did nothing. |
| `ran` | boolean | `true` when the run worked. |
| `records_read` | integer | Intake documents read. |
| `decisions_proposed` | integer | Proposals made. |
| `already_decided` | integer | Records skipped because an approved decision holds their id. |
| `deleted` | integer | Intake records deleted for being older than 48 hours. |
| `campaign_records_left` | integer | Campaign records inside the window; nothing reads them yet. |
| `unreadable` | integer | Documents left alone because they could not be read as a record. |
| `stopped` | string or null | `page_cap`, `time_budget`, `proposal_cap` or `delete_queued` when a bound ended the run early. The next run continues. |
| `audit` | string | `emitted` or `failed`: whether the platform accepted the run's best-effort event. |

The run tries to emit one audit event, `extensions.marketing_campaign_optimization_agent.daily_analysis_run`, with the schedule name, the outcome (`skipped`, `ran` or `failed`), a reason when there is one and the counts above. It holds no id and no number from your records. This page makes no claim that an event is written on every run; a failed emit never undoes the run.

**Errors**

| Code | Status | When | What to do |
|---|---|---|---|
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_CALLER_NOT_ALLOWED` | 403 | The caller is not the `campaign-daily-analysis` schedule. | Nothing: only the scheduler calls this route. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_READ_FAILED` | 502 | The intake or a decision could not be read. | The next scheduled run tries again. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_WRITE_FAILED` | 502 | A proposal was not queued. | The next scheduled run tries again. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_ERASE_FAILED` | 502 | A stale intake record could not be deleted. | The next scheduled run tries again. |
| `COLLECTION_MISSING` | 409 | A collection does not exist in the project. | Create it. |

## 3. Tables

The extension uses three documents collections in the project and declares no schema or index for any. `campaign_actions` and `ab_test_decisions` are written only through approved proposals; `campaign_metrics_intake` is written directly by `PUT /intake/metrics` and by nothing else. All three are read by the extension (`documents read`) and by anything else you grant, and deleted by the erase routes (`documents delete`). The extension declares no retention period; one is declared when the platform provides the field. The daily check deletes intake records stored more than 48 hours ago when it runs, which is how the check works and not a retention period.

### `campaign_actions`

| | |
|---|---|
| Written by | the approval of a proposal from `POST /analysis/run` |
| Deleted by | `DELETE /campaigns/{campaign_id}/recommendations` |
| Largest read | 500 records for a list; 1 for a single run |

| Field | Type | Null | Default | Meaning |
|---|---|---|---|---|
| `run_id` | string | no | | UUID of the run. |
| `campaign_id` | string | no | | The `campaign_id` sent. |
| `platform` | string | no | | The label sent. |
| `window` | string | no | | The label sent. |
| `action` | string | no | | One of the six actions. |
| `confidence` | number | no | | 0 to 1. |
| `estimated_impact` | string | no | | `low`, `medium` or `high`. |
| `segment_shifts` | array of `{ segment_id, direction }` | no | `[]` | May be empty. |
| `rationale` | string | no | | At most 600 characters. |
| `action_model` | string | no | | The model that made it (`phi-3-mini` unless changed). |
| `action_at` | ISO 8601 timestamp | no | | When the proposal was made. |

### `campaign_metrics_intake`

| | |
|---|---|
| Written by | `PUT /intake/metrics` only |
| Deleted by | the daily check (records stored more than 48 hours ago), `DELETE /ab-tests/decisions/{experiment_id}` and `DELETE /campaigns/{campaign_id}/recommendations` |
| Largest read | 200 records a page, 5 pages, in the daily check |

| Field | Type | Null | Default | Meaning |
|---|---|---|---|---|
| `id`, `record_id` | string | no | | The 32-character key (first 32 hex of a hash of kind, campaign or experiment id and window). |
| `kind` | string | no | | `campaign` or `ab_test`. |
| `queued_at` | ISO 8601 timestamp | no | | The server time the record was stored. |
| `window` | string | no | | The label sent. |
| `campaign_id` | string | kind `campaign`: no; kind `ab_test`: yes | absent | The `campaign_id`. |
| `experiment_id` | string | kind `ab_test` only | absent | The `experiment_id`. |
| `platform`, `impressions`, `clicks`, `conversions`, `spend_major_units`, `budget_major_units`, `currency`, `ctr`, `cpa`, `conversion_rate` | string or number | kind `campaign` only | absent | The figures sent. |
| `segments` | array of `{ segment_id, impressions, conversions, spend }` | kind `campaign` only | `[]` | No label. |
| `variants` | array of `{ variant_id, impressions, conversions, spend_major_units? }` | kind `ab_test` only | | As sent. |

### `ab_test_decisions`

| | |
|---|---|
| Written by | the approval of a proposal from `POST /ab-tests/decisions` or from `POST /schedules/daily-analysis` |
| Deleted by | `DELETE /ab-tests/decisions/{experiment_id}` and `DELETE /campaigns/{campaign_id}/recommendations` |
| Largest read | 500 records for a list or a single experiment |

| Field | Type | Null | Default | Meaning |
|---|---|---|---|---|
| `decision_id` | string | no | | UUID of the decision; `sched-` and 32 hex characters for a decision from the daily check. |
| `experiment_id` | string | no | | The `experiment_id` sent. |
| `campaign_id` | string | yes | absent | The `campaign_id`, when sent. |
| `window` | string | no | | The label sent. |
| `status` | string | no | | `running`, `declared` or `inconclusive`. |
| `winner_variant` | string | yes | absent | Present only when `declared`. |
| `confidence` | number | no | | 0 to 1, computed in code. |
| `variants` | array of object | no | | `{ variant_id, impressions, conversions, spend_major_units? }` as sent. |
| `rationale` | string | no | | At most 600 characters. |
| `guard_note` | string | yes | absent | Present only when the check changed the model's answer. |
| `decision_model` | string | no | | The model that made it (`phi-3-mini` unless changed), or `deterministic-guard` for a decision from the daily check. |
| `decided_at` | ISO 8601 timestamp | no | | When the proposal was made. |
| `declared_at` | ISO 8601 timestamp | yes | absent | Present only when `declared`. |

## 4. Settings

Seven install settings control the extension. A request body never changes one; each is read fresh on every request. The model, audit, action and confidence settings apply to `POST /analysis/run` and `POST /ab-tests/decisions`; the daily check calls no model, so it uses only the first two and the confidence target. A setting that cannot be read or is not valid refuses an analysis run or an A/B decision run with 503 and sends nothing to the model.

| Key | Type | Default | Values | Takes effect | Who can change it |
|---|---|---|---|---|---|
| `scheduled_analysis_enabled` | boolean | off | `true` or `false` | The next daily check reads the new value | A project admin, in the extension's install settings, with a fresh step-up |
| `max_ab_decisions_per_run` | integer | 10 | 1 to 50 | The next daily check reads the new value, only while the check is on | A project admin, in the extension's install settings, with a fresh step-up |
| `inference_models_allowlist` | list | `["phi-3-mini"]` | `phi-3-mini`, `mistral-7b`; distinct; at most 2 | The next analysis or A/B decision run | A project admin, in the extension's install settings, with a fresh step-up |
| `default_inference_model` | enum | `phi-3-mini` | `phi-3-mini`, `mistral-7b`; must be on the allowlist | The next analysis or A/B decision run | A project admin, in the extension's install settings, with a fresh step-up |
| `audit_inference_execution_enabled` | boolean | off | `true` or `false` | The next analysis or A/B decision run | A project admin, in the extension's install settings, with a fresh step-up |
| `recommendation_types_enabled` | list | all six actions | `increase_budget`, `decrease_budget`, `pause_campaign`, `reallocate_segment`, `duplicate_campaign`, `no_change`; distinct; empty refuses analysis runs | The next analysis run | A project admin, in the extension's install settings, with a fresh step-up |
| `ab_confidence_target_pct` | integer | 95 | 95 to 99 | The next A/B decision run and the next daily check | A project admin, in the extension's install settings, with a fresh step-up |

## 5. Events the extension writes

The agent sends no notifications. With `audit_inference_execution_enabled` on, each model call tries to emit one audit event, `extensions.marketing_campaign_optimization_agent.inference_executed`, with the model, the outcome and the tokens used, and no campaign or experiment content; the platform stores no extension audit events yet, so the emit may be refused, which changes nothing in the run and shows as `audit: failed` in the answer. The daily check tries to emit one audit event per run, `extensions.marketing_campaign_optimization_agent.daily_analysis_run`, with counts only, and reports in its response whether the platform accepted it (see `POST /schedules/daily-analysis`). No claim is made that an event is written on every run.

## 6. Errors

All errors use the envelope `{ "ok": false, "error": string, "code": string }`; `COLLECTION_MISSING` adds `collection`, the name of the missing collection. `error` is a fixed message, except `K9O_VALIDATION_ERROR`, whose message names the field. No error carries a `reason`.

| Code | Status | Condition | A retry can succeed |
|---|---|---|---|
| `K9O_VALIDATION_ERROR` | 400 | A body, path or query value breaks a rule in section 2. | After you fix it. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_RUN_NOT_FOUND` | 404 | No approved run has the id. | After approval. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_AB_EXPERIMENT_NOT_FOUND` | 404 | No approved decision exists for the experiment. | After approval. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_NO_PERFORMANCE_DATA` | 412 | The variants are empty or have no impressions. | After you send figures. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_MODEL_OUTPUT_INVALID` | 422 | The model's answer failed validation. | Yes, the model may answer differently. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INFERENCE_FAILED` | 502 | The model call failed. | Yes. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_WRITE_FAILED` | 502 | A proposal was not made. | Yes, once the cause is fixed. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_READ_FAILED` | 502 | A collection read failed. | Yes. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_ERASE_QUEUED` | 409 | A delete was queued for approval and not applied. | After the queued change is approved or the policy is lifted. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_ERASE_FAILED` | 502 | A read or delete failed, or more than 5,000 records match. | Yes. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INTAKE_TOO_LARGE` | 413 | An intake record is over 32 KiB. | After you shrink it. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INTAKE_FULL` | 429 | The intake holds 500 records and the key is new. | After old records are deleted. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_INTAKE_FAILED` | 502 | An intake record was not stored. | Yes, once the cause is fixed. |
| `MARKETING_CAMPAIGN_OPTIMIZATION_AGENT_CALLER_NOT_ALLOWED` | 403 | The schedule route was called by something other than the scheduler. | No. |
