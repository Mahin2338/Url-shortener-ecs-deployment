# URL Shortener on ECS

FastAPI stores short links in DynamoDB. Fargate tasks run in private subnets and use VPC endpoints without a NAT gateway.

## Request path

```mermaid
flowchart LR
  Browser -->|HTTPS| CF[CloudFront]
  CF -->|VPC origin| ALB[Internal ALB]
  ALB --> ECS[Fargate]
  ECS -->|Gateway endpoint| DB[(DynamoDB)]
  ECS -->|Interface endpoints| ECR[ECR and CloudWatch Logs]
  ECS -->|Gateway endpoint| S3[S3 image layers]
```

The dev demo is IP-restricted. A short link shares that restriction. Production is a separate Terraform configuration. The diagram shows the app path and its private AWS dependencies. See [the walkthrough](WALKTHROUGH.md) for a demo sequence.

## Run the tests

From the repository root with Python 3.13 installed, run

```sh
cd url-shortener/app
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements-dev.txt
.venv/bin/python -m pytest -q
```

Tests mock the DynamoDB table and need no AWS credentials.

## Terraform environments

Both environments use the same seven modules in London. Neither VPC has a NAT gateway. Each stack incurs its own load balancer, interface endpoint, compute and storage charges.

| Setting | dev | prod |
|---|---|---|
| Resource prefix and ECR repository | `url-shortener-dev` | `url-shortener-prod` |
| VPC | `10.10.0.0/16` | `10.20.0.0/16` |
| Fargate tasks | 1 | 2 |
| Log retention | 7 days | 30 days |
| DynamoDB deletion protection | Off | On |
| S3 state key | `url-shortener/envs/dev/terraform.tfstate` | `url-shortener/envs/prod/terraform.tfstate` |

## CI and releases

Pull requests run Ruff, pytest, a Docker build, Trivy, Terraform formatting, validation and TFLint without AWS credentials. Fixable HIGH and CRITICAL image vulnerabilities and HIGH or CRITICAL infrastructure findings block the release. Require these checks and review of workflow changes on main.

After bootstrapping both services, set the following GitHub environment variables. Use the matching Terraform outputs for each account.

| Environment | Variables |
|---|---|
| `dev`, `prod` | `AWS_ROLE_ARN` from `github_role_arn`, prod also needs `APP_URL` from `app_url` |
| `plan-dev`, `plan-prod` | `AWS_PLAN_ROLE_ARN` from bootstrap's `plan_role_arns`, `TF_STATE_BUCKET` from `state_bucket`, `TF_STATE_KMS_KEY_ARN` from `state_kms_key_arn`, `BOOTSTRAP_IMAGE_TAG` from the initial image push |

Restrict all four environments to main. Require reviewers for prod. Run **Terraform CI** manually on main for a read-only preview against saved state. This uses the bootstrap bucket, skips live resource refresh and takes no lock. Run a fresh, locked plan before any manual apply. Treat state access as sensitive.

Pushing application, workflow, script or infrastructure changes to main runs both CI workflows. Pushes deploy to dev only. To promote a release, manually run Release on main with `promote_to_prod` enabled. That run deploys the same scanned image artifact to dev and then prod. Approve within seven days. Each environment pushes an immutable tag and uses the ECR digest in the ECS task definition. A digest mismatch blocks production. The release verifies the active revision, task counts and completed ECS rollout. The ALB checks `/healthz` in both environments. Prod also probes the public HTTPS endpoint. On failure the workflow restores the previous revision only if the failed revision is still active. Check ECS events if rollback fails. The health endpoint does not exercise DynamoDB.

Terraform creates the initial service. Later releases copy the active task definition and update its image. Terraform ignores the service revision to avoid rolling back releases. For CPU, memory, role or other task definition changes, review and explicitly roll out the new Terraform revision with the intended image before the next release. CI never applies Terraform.

### Isolated dev deployment

For a standalone test, use the dev root only. Store `allowed_ipv4` (one public IPv4 address without a suffix), `image_tag` and `enable_github = false` in the ignored `infra/envs/dev/dev.auto.tfvars` file. For OIDC releases set `enable_github = true` after configuring the main-only dev environment and OIDC provider. For automated dev plans supply `DEV_ALLOWED_IPV4` in the plan-dev environment. Initialize with `scripts/init-state.sh dev`. Review a saved plan before applying it. Never use the EKS state bucket. If the client address changes, update the file and review the ingress change.

A state-only bootstrap uses the S3 bucket, public access block, versioning and encryption resources. A full bootstrap additionally provisions account-level OIDC and plan roles. In isolated mode the GitHub runner builds the artifact, while AWS publishing and deployment use the selected local AWS profile. Dev release checks use the ECS API so the GitHub runner needs no exception to the viewer allowlist. Test the full link flow from an allowed address.

### Existing deployments

Before changing backends, check the old bucket and back up existing state securely. Migrate existing Shortener state deliberately to the dedicated bucket and new project-specific key. Never reuse another project’s state. Pointing at an empty bucket can create duplicate resources. The new names and CIDRs can replace infrastructure, including DynamoDB. Back up and migrate links before approving any replacement. Nonempty ECR repositories are protected from forced deletion.

### GitHub OIDC and IAM

Before bootstrapping, check IAM for `token.actions.githubusercontent.com`. If it already exists, confirm its audiences include `sts.amazonaws.com` and set `create_github_provider = false` in `infra/bootstrap/terraform.tfvars`. Otherwise bootstrap creates the provider once per account. For an existing bootstrap, review and apply its changes before planning the environments.

Each environment creates a GitHub publisher role restricted to this repository ID, its exact environment subject and the main branch. It can authenticate to ECR, inspect its repository and push images there. Once the ECS module is applied, this role can also roll out revisions of its own service and pass only its two ECS roles. It can describe task definitions in London. Never store credentials in task definitions. ECS uses a separate execution role to pull images and write logs. Application tasks can only get and put items in their own DynamoDB table.

1. Create GitHub environments `dev` and `prod`. Restrict both to `main` and configure production reviewer approval before enabling access.
2. After applying each environment, run `terraform -chdir=infra/envs/dev output -raw github_role_arn` or use the prod directory. Save the matching ARN as the GitHub **environment variable** `AWS_ROLE_ARN`. No AWS keys are needed.
3. Once the workflow is on main, run **Check AWS OIDC** manually for each environment. It checks the assumed role and ECR repository without publishing an image or updating a service.

If the repository is renamed, forked or switches to immutable OIDC subjects, review the trust policy before deployment.

### Bootstrap a new account

Use Terraform 1.10 or later and verify the selected AWS profile. Run once from the repository root. Review the bootstrap plan before applying it.

```sh
aws sts get-caller-identity
terraform -chdir=infra/bootstrap init
terraform -chdir=infra/bootstrap plan
terraform -chdir=infra/bootstrap apply
```

Keep the bootstrap's local state secure and backed up. Its private, versioned S3 bucket uses a rotating customer-managed KMS key. State writers need kms:Encrypt, kms:Decrypt and kms:GenerateDataKey on that key. Historical versions incur storage charges. Restrict access to each environment's state and lock file using IAM. Separate keys alone do not enforce permissions.

For an existing bucket, review and apply the encryption and key changes first. Update any existing plan role policies and GitHub plan variables before the next hosted plan. For each existing checkout, confirm the bucket and environment are unchanged, then run `terraform -chdir=infra/envs/dev init -reconfigure -backend-config="bucket=$(terraform -chdir=infra/bootstrap output -raw state_bucket)" -backend-config="kms_key_id=$(terraform -chdir=infra/bootstrap output -raw state_kms_key_arn)"` (substitute prod when appropriate). New state writes use KMS. Existing versions retain their original encryption. Keep the key available for restores.

### First deployment

Choose `dev` or `prod` explicitly. Use the corresponding bucket if deploying to separate accounts. For a new environment, create ECR first so ECS can pull the initial image. The targeted apply below is only for that first repository. Review each plan before approving it.

```sh
environment=dev
root="infra/envs/$environment"
./scripts/init-state.sh "$environment"
terraform -chdir="$root" apply -target=module.ecr -var=image_tag=bootstrap
./url-shortener/app/push-to-ecr.sh "$environment" RUN_ID
```

For initial dev setup, replace RUN_ID with a successful **Application CI** push run for the checked-out commit. For initial production setup use a manual Application CI run on main after approval. GitHub-hosted runners build, start and scan the image. The helper loads the tested artifact and pushes it to ECR without rebuilding it. Use the printed tag for the full plan. Subsequent main releases use the hosted release workflow.

```sh
export TF_VAR_image_tag=REPLACE_WITH_PRINTED_TAG
terraform -chdir="$root" plan
```

### HTTPS in dev and prod

Run `terraform -chdir=infra/envs/dev output -raw app_url` to get the CloudFront HTTPS address. The viewer function restricts access to the configured public IPv4 address. Anyone sharing that address can access the demo. Update `allowed_ipv4` and review a dev plan if your public IP changes.

Each environment has its own AWS WAF web ACL with the AWS Common Rule Set. The load balancer drops invalid headers. WAF and the shared state KMS key incur charges. Test normal link creation after enabling WAF and review blocked requests via CloudWatch metrics.

HTTP redirects to HTTPS at CloudFront. TLS ends there. The internal load balancer accepts HTTP on port 8080 from the CloudFront origin-facing prefix list. The private hop is unencrypted. The Trivy AWS-0054 exception applies only to this listener and expires on 17 March 2027. Reassess origin TLS before that date.

The old public load balancer hostname is retired. Existing DynamoDB short IDs still work as paths on the new hostname. Browser-local history stays with the original origin. For automated production deployment, use the prod CloudFront URL as `APP_URL`. The prod configuration uses a separate distribution with no viewer IP restriction. Review public access and abuse controls before deploying prod.

### Verify logging after deployment

CloudWatch Logs retains records for 7 days in dev and 30 days in prod. Ingestion and storage incur charges. Replace the dev suffix with prod for the production stack.

- In us-east-1, check `/aws/vendedlogs/cloudfront/url-shortener-dev` after requesting `/healthz`. Look for the method, status, timing and edge result. [CloudFront standard logging v2](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/standard-logging.html) excludes viewer IPs, paths, query strings and cookies in this configuration. Trivy 0.70.0 still reports AWS-0010 because the distribution has no legacy logging block. Verify delivery before closing the finding.
- In eu-west-2, check `/aws/vpc-flow-log/url-shortener-dev` for rejected traffic. These records include network addresses and ports. An idle VPC may have no rejected traffic.
