# Example: a goal

A complete goal for a two-service project, `api` and `dashboard`. The first file is `project-management/goals/sign-in-lands-on-dashboard/GOAL.md`.

```markdown
# Goal: Sign-in lands on the dashboard

- **slug**: sign-in-lands-on-dashboard
- **status**: ready
- **services**: api, dashboard
- **budget**: rounds 6 · stall 2
- **security_level**: elevated
- **depends_on**: none
- **serves**: none
- **source**: none
- **created**: 2026-03-04

## Objective
A signed-in user who opens /login goes straight to the dashboard. The "not open yet"
panel is gone. The session is looked up on the two auth routes only, so public pages
stay fast.

## Contract
| id | assertion | verifier |
|----|-----------|----------|
| C1 | the "not open yet" panel is gone from the dashboard | grep: 'not open yet' ∉ dashboard/src |
| C2 | the session is looked up on /login and /callback, and on no other route | test: api -k needs_session |
| C3 | GET /login with a valid session answers 302 to / | probe: GET $BASE/login → 302 / |
| C4 | every onboarding step uses the formal register | judge: read each step — threshold: zero exceptions |

## Invariants
| id | invariant | check |
|----|-----------|-------|
| I1 | no has_onboarded flag appears | grep: 'has_onboarded' ∉ api, dashboard |
| I2 | a request without a session still gets 401 on /me | probe: GET $API/me → 401 |

## Terrain (non-binding)
`api/auth/session.py:41` looks the session up in a middleware, so on every route.

## Preconditions
Both services run locally. `$SESSION` is a valid test session cookie.

## Open Questions
```

And the rows of its `measure.sh`. The first part of the file, left out here, defines `check`, `judge`, `absent` and one `tests_*` helper per service.

```sh
BASE=${MEASURE_BASE_URL:-http://localhost:3000}; export BASE
API=${MEASURE_API_URL:-http://localhost:8000}; export API

check C1 'panel text gone'           absent 'not open yet' dashboard/src
check C2 'lookup on two routes only' tests_api -k needs_session
check C3 'sign-in lands on /'        sh -c 'curl -s -o /dev/null -w "%{http_code} %{redirect_url}" -b "$SESSION" "$BASE/login" | grep -q "^302 .*/$"'
judge C4 'read each onboarding step for the formal register — threshold: zero exceptions'
check I1 'no has_onboarded flag'     absent 'has_onboarded' api dashboard
check I2 '/me still needs a session' sh -c '[ "$(curl -s -o /dev/null -w "%{http_code}" "$API/me")" = 401 ]'
```

On the code of the day it was written:

```
C1 FAIL  rc=1 dashboard/src/Home.tsx:18: <p>not open yet</p>  [0s]
C2 FAIL  rc=5 no tests ran  [2s]
C3 FAIL  rc=1  [0s]
C4 JUDGE  read each onboarding step for the formal register — threshold: zero exceptions
I1 PASS  no has_onboarded flag  [0s]
I2 PASS  /me still needs a session  [0s]
SCORE 0/3 · INVARIANTS 2/2 · JUDGE 1 pending
```

Each red row is red because the thing does not exist yet. That is what makes the goal ready.
