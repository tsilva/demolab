# Production delivery

Successful push CI on `main` starts the [Production workflow](../.github/workflows/production-delivery.yml).
A manual dispatch also requires successful CI for the current commit.
DemoLab checks the repository ID, workflow, CI run and attempt, and current
branch tip before passing the [project settings](../.github/scripts/production-delivery.json)
to the shared build.

The pinned [Vercel prebuilt workflow](https://github.com/tsilva/.github/blob/de3e3b4789d367009d4e771c1f648a7da3a993db/.github/workflows/vercel-prebuilt.yml)
builds in GitHub Actions and stages the output without assigning domains.
DemoLab passes `promote: false` so its final job can verify the returned
deployment ID against the exact commit, run and attempt. It rechecks CI, the
repository link, the current branch tip and the domain before promoting that
same deployment. Vercel Git deployments stay disabled.

## Deployment access

Both the shared build and the promotion job use DemoLab’s GitHub `Production`
environment, restricted to the `main` branch. The owner-approved deployment
credential is a Vercel token scoped to the `demolab` project, stored only as
the environment secret `VERCEL_TOKEN`. This is a deployment bootstrap credential.
The static site has no application secrets or public build settings. Adding
any requires a separate review of the Infisical allowlist and delivery path.

To rotate the credential before it expires, create a replacement scoped to
the same project, update the environment secret and verify a successful
delivery before retiring the previous token. Never use a team-wide token.

## Verify the release

Check the `Production READY` line against the successful CI SHA and confirm
that `demolab.tsilva.eu` serves the same deployment over HTTPS. If a check fails
after promotion, verify the live alias before retrying. When a new attempt is
needed, rerun the full workflow so the staged deployment belongs to that attempt.
