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
