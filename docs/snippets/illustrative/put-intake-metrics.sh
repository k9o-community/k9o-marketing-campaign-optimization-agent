#!/usr/bin/env bash
# Store one A/B experiment's numbers in the intake for the daily check. Needs the PROJECT_EDITOR role.
set -euo pipefail
gateway_url="<gateway-url>"
project_slug="<project-slug>"
: "${K9O_OPERATOR_TOKEN:?Set K9O_OPERATOR_TOKEN to an operator token.}"

curl --silent --show-error --write-out '\nHTTP %{http_code}\n' \
  --request PUT \
  --header "Authorization: Bearer ${K9O_OPERATOR_TOKEN}" \
  --header "Content-Type: application/json" \
  --data '{
  "kind": "ab_test",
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
  "${gateway_url}/@${project_slug}/extensions/marketing-campaign-optimization-agent/api/intake/metrics"
