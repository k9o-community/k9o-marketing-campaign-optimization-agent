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
