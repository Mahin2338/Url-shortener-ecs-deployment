#!/usr/bin/env bash
set -euo pipefail
# Only publish a successful GitHub-hosted build of the checked-out commit.
repo=Mahin2338/Url-shortener-ecs-deployment
run_id=${2:?Provide the Application CI run ID}

case "${1:-}" in
  dev|prod) environment=$1 ;;
  *) echo "Usage: $0 dev|prod RUN_ID" >&2; exit 1 ;;
esac

region=eu-west-2
repository=$(aws ecr describe-repositories --region "$region" --repository-names "url-shortener-$environment" \
  --query 'repositories[0].repositoryUri' --output text)
commit=$(git rev-parse HEAD)
build=$(gh run view "$run_id" --repo "$repo" --json conclusion,headSha,workflowName,event \
  --jq '[.conclusion, .headSha, .workflowName, .event] | join(" ")')
[[ "$build" == "success $commit Application CI push" || "$build" == "success $commit Application CI workflow_dispatch" ]] || { echo "Expected a successful runner build of HEAD" >&2; exit 1; }
if [[ "$environment" == prod ]]; then
  [[ "$commit" == "$(gh api "repos/$repo/commits/main" --jq .sha)" ]] || exit 1
fi
tag="$commit-$run_id"
image="$repository:$tag"

work=$(mktemp -d)
trap 'rm -f "$work/image.tar.gz"; rmdir "$work"' EXIT
gh run download "$run_id" --repo "$repo" --name tested-image --dir "$work"
docker load -i "$work/image.tar.gz"
docker tag shortener:tested "$image"
aws ecr get-login-password --region "$region" | docker login --username AWS --password-stdin "${repository%%/*}"
docker push "$image"
echo "Pushed $image"
echo "TF_VAR_image_tag=$tag"
