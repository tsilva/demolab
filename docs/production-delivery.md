# Production delivery

Successful main-push CI starts the [Production workflow](../.github/workflows/production-delivery.yml).
Manual delivery also requires successful CI for the exact current commit.
The workflow rechecks the repository, the CI workflow, the selected run and
attempt, and the current tip of `main`.

When configured, the approved pinned shared workflow synchronizes its fixed
Infisical allowlist to Vercel Production before the build. The app build uses
only its explicit public build settings. Private runtime settings remain in
the approved runtime destination. The GitHub `Production` environment supplies
the project-scoped Vercel deployment token to steps that call Vercel.

GitHub Actions builds the authorized commit. Vercel receives the prebuilt
output, staged without domain assignment. Before promotion the workflow
verifies the READY staged deployment, exact commit, Actions run and attempt.
It rechecks the current main commit and the registered domains, promotes the
same deployment, and verifies all Production aliases. Automatic Vercel Git
deployments stay disabled.

Verify the release against the successful CI SHA and the `Production READY`
line. The live HTTPS hostname should resolve to that release. A failed gate
keeps delivery from reporting success. Before retrying a post-promotion
verification failure, confirm which deployment the domain currently serves.

The [setup skill](https://github.com/tsilva/private-skills/tree/main/skills/private-skills_setup-production-delivery)
maintains this scaffold.
