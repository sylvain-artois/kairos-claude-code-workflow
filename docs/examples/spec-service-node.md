# acme_dashboard — Spec

> Next.js dashboard exposing analytics, content drafts, and crawl status to business users of the Acme SaaS platform.

## Identity & Commands

- **name**: acme_dashboard
- **path**: acme_dashboard
- **language**: TypeScript 5.4
- **framework**: Next.js 15 (App Router)
- **test_command**: `pnpm --filter acme_dashboard test`
- **lint_command**: `pnpm --filter acme_dashboard lint`
- **review_command**: review-dashboard
- **suggest_test_plan**: true
- **security_review**: true
- **security_level**: elevated
- **security_command**: `pnpm --filter acme_dashboard audit --prod`
- **docs_dir**: acme_dashboard/docs/reference

> In a real spec the section below is not fenced; it is here because this example does not ship the four pages. One of them is shown in [docs-page-example.md](docs-page-example.md).

```markdown
## Documentation

- [Analyses](docs/reference/analyses.md): listing and reading analyses, the cached snapshot when the API is slow, polling, CSV exports
- [Content](docs/reference/content.md): drafts, publishing, who may publish
- [Accounts](docs/reference/accounts.md): sessions, business membership, Clerk and Stripe webhooks, signature failures
- [Running it](docs/reference/running.md): environment variables, health check, ports, upstream services
```
