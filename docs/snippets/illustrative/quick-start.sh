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
