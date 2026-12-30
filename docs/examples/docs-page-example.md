# Analyses

> An analysis scores how visible a business is, from what the crawler read. The dashboard lists analyses, shows one in full, and exports them.

Collecting the pages is `acme_api`'s work; the dashboard only asks for it.

## How it works

1. A member of the business opens the list, or asks for a new crawl.
2. The dashboard forwards the request to `acme_api`, which crawls the site and writes the analysis.
3. The page polls the status every 30 s and shows the analysis once it is ready.

## Who may see what

Every procedure needs a valid session. Without one it returns `UNAUTHORIZED`, before any database access.

A user sees the businesses they are a member of (`business_members`). **WHEN** `crawl.trigger` is called for another business **THEN** it returns `FORBIDDEN`, and nothing is forwarded.

## When the API is slow

**WHEN** `acme_api` does not answer within 2 s **THEN** the page shows the last rendered snapshot, under a "stale data" banner.

## Procedures

| Procedure | Type | Returns |
|---|---|---|
| `analysis.list` | query | the business's analyses, paginated |
| `analysis.byId` | query | one analysis with its full breakdown |
| `crawl.trigger` | mutation | an acknowledgement; the crawl runs in `acme_api` |

## Data

`acme_api` owns `analysis_runs`. The dashboard never writes to it. Columns are in `src/db/schema.ts`.

The export writes `public/exports/{business_id}/{date}.csv`, kept for 7 days.

## Limits

- There is no push channel: a new analysis can take 30 s to appear.
- Pagination is offset-based and slows down past about 10,000 rows per business.

## Code

| Part | Where |
|---|---|
| Procedures | `src/server/routers/analysis.ts` |
| Snapshot and banner | `src/app/analyses/snapshot.ts` |
