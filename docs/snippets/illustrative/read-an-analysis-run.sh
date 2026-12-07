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
