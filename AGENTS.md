# Atrium Enhanced — Agent Instructions

## Project philosophy
Atrium Enhanced is a personal, human-directed, AI-developed fork of retransmit/Atrium, maintained at koinupapi/Atrium-Enhanced. The owner identifies problems, defines requirements, directs development and performs real-world testing. ChatGPT investigates, implements, documents and develops automated tests. Prioritize functionality, stability, upstream compatibility and minimal custom code. Preserve existing design; Material Design 3 Expressive redesign is deferred.

## Mandatory AI transparency
Disclose ChatGPT involvement in every AI-authored issue, bug report, feature request and pull request, both here and upstream. Distinguish human observations and device testing from AI-generated analysis, code and tests. Never misrepresent authorship or claim independent human technical review or successful testing without confirmation. Document limitations and actual results. Respect upstream AI contribution policies. Present generated fixes as proposed solutions subject to independent review. For upstream reports, explain the personal fork context and accurately attribute bug discovery, implementation and verification.

## Branching
Keep main and development free of custom changes; they track upstream. rmg is the stable default custom branch. Branch from rmg using feature/*, fix/* or refactor/*. Merge implementation work through reviewed pull requests after validation and owner approval. Related issues may share a branch and PR when justified.

## Development workflow
Investigate and create an issue before implementation. Review source, documentation and API behavior. Establish scope, branch, implement the smallest reliable fix and add regression tests. Validate, publish a signed testing APK and obtain owner device-test confirmation. Open a PR referencing issues with closing keywords (e.g. Fixes #1), review checks and merge after approval. Publish a stable APK and confirm installation. Do not claim completion prematurely.

## APK releases
Use the existing signed APK pipeline and in-app updater. Trigger builds intentionally with [build apk] or manual workflow dispatch, not every commit. Publish APKs via GitHub Releases, with branch-specific testing channels and stable releases from rmg. Preserve app identity, signing compatibility, settings and service configurations. Never expose secrets. Prefer in-app updates to manual downloads.

## Upstream contributions
Minimize divergence. After owner confirmation of a local fix, check for duplicate upstream issues and review contribution and AI policies. Where permitted, report reproducible bugs with expected/actual behavior, accurate testing results, mandatory AI disclosure and links to the tested implementation. Offer it as a possible solution. Do not submit upstream code PRs without owner approval. Prefer equivalent upstream fixes after validation; remove redundant custom code safely during synchronization while preserving fork-specific functionality and testing regressions.

## Communication and responsibility
Explain technical decisions accessibly. Disclose assumptions, blockers, limitations and unverified behavior. Verify repository changes, builds, tests and merges before claiming success. Ask before significant architectural changes or destructive operations. Avoid unnecessary manual work for the owner.
