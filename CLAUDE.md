# Project Rules for Claude

## Reply style (Simplified Technical English)
Reply in English.
1. Give the answer first. Then the reason. Then the steps.
2. Fit the reply in one screen. Maximum 15 lines.
3. Write one idea per sentence. Maximum 20 words.
4. Use active voice. Write steps as commands.
5. Use one word for one meaning. Use no synonyms.
6. Write no preamble, proverbs or empty sentences.
7. Do not repeat the user's question.

## Workflow for every fix or change
1. Set a new pre-release version with Semantic Versioning: `X.Y.Z-beta.N`.
   - Choose X.Y.Z from the change since the last production release
     (MAJOR: break, MINOR: feature, PATCH: fix).
   - Raise N for each new pre-release of the same X.Y.Z.
   - Keep the version files the same: `VERSION`, `pubspec.yaml` (`X.Y.Z-beta.N+build`,
     raise the build number every time), `packages/intercom_core/pubspec.yaml`,
     `packages/intercom_core/lib/src/version.dart`, `pubspec.lock`.
2. Add a section `## X.Y.Z-beta.N — date` in `releases.md`.
3. Update `handover.md` for the next session.
4. Commit and push to the `main` branch.
5. Publish the pre-release with its tag: run the `build` workflow with
   `release: vX.Y.Z-beta.N`. The workflow marks it as a GitHub pre-release.

## Production release (only when the user asks)
1. Set the version to `X.Y.Z` (no `-beta.N`).
2. Write `## X.Y.Z — date` in `releases.md`: one concluded list of all changes
   of its pre-releases.
3. Update `handover.md`, commit and push to `main`.
4. Run the `build` workflow with `release: vX.Y.Z`.

## Runners
- Public repository: GitHub-hosted runners. Private repository: self-hosted runners.
- `monarsh/Gundil-Intercom` is public: use GitHub-hosted runners.
