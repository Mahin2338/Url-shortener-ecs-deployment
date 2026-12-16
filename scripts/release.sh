#!/usr/bin/env bash
set -euo pipefail

case "${1:-}" in
  dev) ;;
  prod) : "${DEV_DIGEST:?Missing tested dev digest}" ;;
  *) echo "Expected dev or prod" >&2; exit 1 ;;
esac
: "${APP_URL:?Set APP_URL for this environment}"
name="url-shortener-$1"
cluster="$name-cluster"
tag="$GITHUB_SHA-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT"
repo=$(aws ecr describe-repositories --repository-names "$name" --query 'repositories[0].repositoryUri' --output text)

docker load -i image.tar.gz
docker tag shortener:tested "$repo:$tag"
aws ecr get-login-password | docker login --username AWS --password-stdin "${repo%%/*}"
docker push "$repo:$tag"
digest=$(aws ecr describe-images --repository-name "$name" --image-ids imageTag="$tag" \
  --query 'imageDetails[0].imageDigest' --output text)
[[ "$digest" =~ ^sha256:[0-9a-f]{64}$ ]] || exit 1
if [[ "$1" == prod && "$digest" != "$DEV_DIGEST" ]]; then
  echo "Production image differs from the tested image" >&2
  exit 1
fi

current_task() {
  aws ecs describe-services --cluster "$cluster" --services "$name" \
    --query 'services[0].taskDefinition' --output text
}

rollout() {
  aws ecs update-service --cluster "$cluster" --service "$name" --task-definition "$1" >/dev/null || return 1
  aws ecs wait services-stable --cluster "$cluster" --services "$name" || return 1
  # A circuit-breaker rollback also reaches steady state.
  [[ "$(current_task)" == "$1" ]]
}

previous=$(current_task)
aws ecs describe-task-definition --task-definition "$previous" --query taskDefinition |
  jq -e --arg image "$repo@$digest" --arg name "$name" '
    select(.family == $name and .containerDefinitions[0].name == $name)
    | del(.taskDefinitionArn,.revision,.status,.requiresAttributes,.compatibilities,
          .registeredAt,.registeredBy,.deregisteredAt)
    | .containerDefinitions[0].image = $image' > task.json
next=$(aws ecs register-task-definition --cli-input-json file://task.json \
  --query taskDefinition.taskDefinitionArn --output text)

if rollout "$next" && curl -fsS --max-time 10 --retry 3 "${APP_URL%/}/healthz" | jq -e '.status == "ok"'; then
  echo "digest=$digest" >> "$GITHUB_OUTPUT"
else
  echo "Release failed. Checking rollback." >&2
  if [[ "$(current_task)" == "$next" ]]; then
    rollout "$previous" || echo "Rollback failed. Check ECS immediately." >&2
  fi
  exit 1
fi
