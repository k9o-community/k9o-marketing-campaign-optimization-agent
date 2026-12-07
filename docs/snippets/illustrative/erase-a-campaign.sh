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
