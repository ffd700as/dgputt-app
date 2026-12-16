# Git strategy

## Branches

| Branch | Purpose |
| ------ | ------- |
| `main` | What is in the stores. Only release PRs and hotfixes are merged here. |
| `develop` | Integration branch and default branch. Every merge is built for testers. |
| `feature/...`, `fix/...` | Work in progress, branched from `develop` |
| `hotfix/...` | Urgent fixes, branched from `main` |

Both `main` and `develop` require pull requests and do not allow force pushes.

## Day to day

```bash
git switch develop && git pull
git switch -c feature/my-change
# work, commit (see commit format in AGENTS.md)
git push -u origin feature/my-change
# open a PR to develop
```

When the PR is merged, a test build goes to TestFlight and Play internal (see [RELEASE.md](RELEASE.md)). Add the label `deploy:dev` to also build the iOS dev app.

## Releases and hotfixes

See [RELEASE.md](RELEASE.md): `develop → main` by PR, approve the production deploy, finish in App Store Connect and Play Console. Hotfixes go `hotfix/... → main`; the workflow opens a PR back to `develop`.

## Tags

`v<version>` (for example `v5.11.0`) is created by the production deploy. Test builds are not tagged; the run summary in *Actions* shows which commit got which build number.
