# Snip · five-minute walkthrough

Open the demo in a fresh browser window on the allowed network. Prepare the repository branch, both CI runs and the architecture diagram in separate tabs. Hide notifications, bookmarks and terminal history. Keep account details, state, environment files and credentials off screen.

| Time | Show | Talking point |
|---|---|---|
| 0:00 | Snip home page | “I built a URL shortener to show how a private ECS workload can use AWS services without a NAT gateway.” |
| 0:25 | Paste `https://aws.amazon.com/ecs/`, shorten, copy and open in a new tab | The app stores a mapping in DynamoDB. A separate request retrieves it and returns a 307 redirect. The demo is restricted to my network. |
| 1:05 | README diagram | CloudFront terminates viewer HTTPS. A VPC origin reaches the internal load balancer over HTTP. Fargate tasks have no public IPs. |
| 1:55 | `infra/modules/networking/main.tf` | Gateway endpoints serve DynamoDB and S3. Interface endpoints reach ECR and CloudWatch Logs. Interface endpoints have a cost even when idle. |
| 2:45 | `infra/envs/dev/main.tf` and `infra/envs/prod/main.tf` | Separate state keys, networks and resource names. Dev runs one task. Prod is defined for two. This demo runs in dev. |
| 3:25 | GitHub Actions on the test branch | Show the actual run results. Application CI tests the app, builds the image, checks mobile and desktop layouts and scans the image. Terraform CI validates and scans infrastructure. |
| 4:10 | `scripts/release.sh` | Explain the proposed main-branch release, image digest verification, ECS health checks and rollback. Isolated dev uses a runner-built image with local publishing. |
| 4:45 | Return to Snip | “I tested both the write and the redirect. A health check alone would miss a broken DynamoDB connection.” |

Only describe controls verified in the live environment as deployed. Show WAF, logging and customer-managed state encryption as Terraform changes until applied and verified. Do not share an IP-restricted demo URL as a public portfolio link.
