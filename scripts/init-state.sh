#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
  dev|prod) ;;
  *) echo "Usage: $0 dev|prod" >&2; exit 1 ;;
esac
bucket=$(terraform -chdir=infra/bootstrap output -raw state_bucket)
key=$(terraform -chdir=infra/bootstrap output -raw state_kms_key_arn)
[[ "$bucket" == url-shortener-state-* ]] || { echo "Unexpected project bucket" >&2; exit 1; }
terraform -chdir="infra/envs/$1" init -backend-config="bucket=$bucket" -backend-config="kms_key_id=${key:?}" -input=false
