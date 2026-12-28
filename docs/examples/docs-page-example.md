# Analyses

> Lists a business's analyses, shows one in full, and exports the history.

## Behavior

**WHEN** a procedure is called without a valid session
**THEN** it returns `UNAUTHORIZED` before any database access.

**WHEN** `crawl.trigger` is called for a business the user does not belong to
**THEN** it returns `FORBIDDEN`, and nothing is forwarded to `acme_api`.

**WHEN** the server cannot reach `acme_api` within 2 s
**THEN** the analysis page shows the last rendered snapshot under a "stale data" banner.

## Procedures

| Procedure | Type | Returns |
|---|---|---|
| `analysis.list` | query | the business's analyses, paginated |
| `analysis.byId` | query | one analysis with its full breakdown |
| `crawl.trigger` | mutation | forwards a crawl request to `acme_api` |

## Data

`analysis_runs` is owned by `acme_api`; the dashboard only reads it. Membership comes from `business_members`.

The export action writes `public/exports/{business_id}/{date}.csv`, kept for 7 days.

## Limits

- Status is polled every 30 s; there is no push channel.
- Pagination is offset-based and slows down past about 10,000 rows per business.
