# Merge Conflicts

This is a personal fork of ScaleTail with my own changes. This page describes the steps to resolve a merge and get the files to pass.

## Steps

### Pulling changes

```text
# add original to as upstream. Just need to do set this once on your machine.
git remote add upstream https://github.com/tailscale-dev/ScaleTail.git

# get changes from repo labeled as upstream
git fetch upstream

# Merge changes without committing. Change "main" if that is not your branch.
git merge upstream/main --no-commit
```

## TODO

- Resolve issue with docker compose config
- Resolve issues with sidecar dependencies
