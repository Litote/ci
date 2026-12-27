# Litote CI

Reusable GitHub Actions workflows and composite actions shared by the Litote repositories.

## Workflows

| Workflow | Purpose | Required permissions |
|---|---|---|
| `zizmor.yml` | Audits the GitHub workflows of the caller with [zizmor](https://docs.zizmor.sh) | `contents: read` |
| `pr-title.yml` | Checks that the pull request title follows Conventional Commits | `pull-requests: read` |
| `gradle-check.yml` | Builds and tests a Gradle project, runs SonarCloud, and optionally runs a macOS job | `contents: read` |
| `gradle-verification.yml` | Regenerates the Gradle verification metadata of a Dependabot pull request | `contents: read` |
| `flutter-update-goldens.yml` | Regenerates the Flutter golden files on macOS in a job without write access, then commits them from another job, opens a pull request and runs the CI on it | `actions: write`, `contents: write`, `pull-requests: write` |
| `dependabot-commit-guard.yml` | Fails when a commit of a Dependabot pull request is not signed by GitHub, or when a commit added to it does not come from the bot, or changes other paths than the given ones | `contents: read`, `pull-requests: read` |
| `dependabot-auto-merge.yml` | Approves and merges the minor and patch updates of the given Dependabot ecosystems, and the Docker digest bumps of the same tag, once the required checks pass | `contents: read`, `pull-requests: read` |
| `update-versions.yml` | Runs a script of the caller that updates the versions Dependabot does not follow, with the highest release published 7 days ago at least, and keeps a pull request of these changes | `contents: read` |

## Composite actions

| Action | Purpose |
|---|---|
| `setup-gradle` | Sets up the JDK and Gradle with the shared cache settings. The Gradle cache key changes every month, so that the cache, which is never cleaned, does not grow without end. With `cache-encryption-key`, keeps the configuration cache between the runs of a job, so that a new commit reuses it when its build configuration is unchanged |
| `detect-changes` | Tells whether the pull request or the pushed commits change code: by default the files of a Gradle build, including its wrapper, properties and resources. Needs a checkout with `fetch-depth: 0` |
| `sonar-gradle` | Runs the aggregated JaCoCo report and the SonarCloud analysis. Does nothing without a token |
| `app-token` | Creates a GitHub App token for the current repository only, `contents: write` by default. Takes the App ID or the client ID, and refuses an empty set of permissions, which would grant every permission of the App |
| `commit-via-api` | Commits local changes through the GitHub API, so that GitHub signs the commit. Keeps the executable bit and the symbolic links. Does nothing when the branch already has this content, or when it no longer matches `expected-head`. With `base`, commits on top of `base` and moves the branch to this commit, for a branch recomputed from the default branch. Its `sha` output is the commit created, empty when nothing was committed |
| `upload-regenerated-files` | Hands regenerated files over to another job, so that the job that runs the build needs no secret. Leaves out the files that git ignores. Runs on Linux and macOS |
| `apply-regenerated-files` | Copies the given paths of `upload-regenerated-files` to the working directory, in the job that commits them |
| `check-abi-additions` | Keeps the regenerated ABI dumps whose changes only add non abstract members, and restores the others from the index, in the job that commits them |
| `check-bot-commits` | Checks the commits of a Dependabot pull request. Does nothing on another pull request |
| `check-excluded-dependencies` | Tells whether a dependency of a Dependabot pull request matches one of the given glob patterns |
| `check-docker-digest` | Tells whether a pull request only changes the digests of the same Docker tags |
| `setup-flutter` | Sets up Flutter, pinned to the exact version of `.flutter-version` |
| `setup-node` | Sets up Node.js at the version of `.nvmrc`, with the npm cache keyed on the given lock files |
| `setup-terraform` | Sets up Terraform, pinned to an exact version, and runs `terraform init` with the committed lock file only, with or without the backend |
| `aws-credentials` | Assumes an IAM role through GitHub OIDC for the next steps of the job. Refuses a role that is not an IAM role ARN, such as the empty value of a secret the run cannot read, and names the session after the repository and the run, for CloudTrail |
| `release-please` | Runs release-please with a GitHub App token, and exposes `release_created` and `tag_name`. Links the pull requests of the release notes to `/pull/N` rather than `/issues/N` (`link-pull-requests`) |
| `set-release-version` | Writes the version of a release tag to `VERSION_NAME` in `gradle.properties`, on Linux and macOS |
| `set-gradle-jvm-args` | Writes `org.gradle.jvmargs` to `gradle.properties`, and adds the line when it is missing, on Linux and macOS |
| `maven-central-publish` | Runs Gradle with the Maven Central credentials and the signing key |
| `publish-draft-release` | Publishes a draft GitHub release as the latest one |
| `docker-publish` | Builds a multi-platform Docker image with its provenance and SBOM, and pushes it to GitHub Container Registry |
| `setup-mkdocs` | Sets up Python and installs MkDocs Material, pinned with hashes in the action, and hides its MkDocs 2 notice |
| `upload-pages` | Uploads a site for `deploy-pages`, in the job that builds it. Names the artifact after the run attempt, so that the job can run again |
| `deploy-pages` | Deploys a site to GitHub Pages, once the GitHub API lists its artifact: `actions/deploy-pages` fails without retrying when it does not see it yet. Uploads the site first with `path` |
| `setup-graalvm` | Sets up GraalVM with native-image, and Gradle with the cache settings of `setup-gradle` |
| `gradle-configuration-cache` | Keeps the configuration cache of the build between the runs of a job. Used by `setup-gradle` and `setup-graalvm` |
| `check-native-arch` | Fails when a native Linux (ELF) binary is not built for the expected architecture (`arm64` by default) |
| `install-mcp-publisher` | Installs `mcp-publisher`, the CLI of the MCP registry, on the `PATH`, after checking its Sigstore signature |

A project that needs services or steps between the build and the analysis uses the composite actions in its own job,
instead of `gradle-check.yml`.

Release workflows stay in each repository, because their jobs differ: Apple targets, the Gradle Plugin Portal, binaries
and documentation come between the shared steps. They are built from these composite actions.

## Releases

Releases are created by release-please from Conventional Commits. Only `feat` and `fix` commits trigger a release.

## Usage

Pin the workflows by SHA, with the tag in a comment, so that Dependabot can update them:

```yaml
jobs:
  zizmor:
    permissions:
      contents: read
    uses: Litote/ci/.github/workflows/zizmor.yml@<sha> # vX.Y.Z

  pr-title:
    if: github.event_name == 'pull_request'
    permissions:
      pull-requests: read
    uses: Litote/ci/.github/workflows/pr-title.yml@<sha> # vX.Y.Z
```

Group the updates of these workflows and actions in `.github/dependabot.yml`, so that a release opens a single pull
request instead of one per workflow or action. Dependabot names each of them by its full path, such as
`Litote/ci/.github/actions/setup-gradle`, so one pattern matches them all. The group applies within one `updates`
entry only: list all the directories in its `directories` rather than in separate entries.

```yaml
  - package-ecosystem: "github-actions"
    directory: "/"
    schedule:
      interval: "weekly"
    cooldown:
      default-days: 7
      exclude:
        - "Litote/*"
    groups:
      litote-ci:
        patterns:
          - "Litote/ci/*"
```

`gradle-check.yml` takes its secrets explicitly:

```yaml
jobs:
  check:
    permissions:
      contents: read
    uses: Litote/ci/.github/workflows/gradle-check.yml@<sha> # vX.Y.Z
    with:
      check-name: Check (JVM / JS / Linux)
      jvm-args: -Xmx3g -Dfile.encoding=UTF-8
      gradle-args: --max-workers=2
      macos-tasks: macosArm64Test iosSimulatorArm64Test compileKotlinIosArm64
    secrets:
      GRADLE_ENCRYPTION_KEY: ${{ secrets.GRADLE_ENCRYPTION_KEY }}
      SONAR_TOKEN: ${{ secrets.SONAR_TOKEN }}
```

Its jobs stop after 60 minutes: `timeout-minutes` and `macos-timeout-minutes` change it, for the Linux and the macOS job.

`gradle-verification.yml` is called from a `pull_request_target` workflow, which keeps the filter on Dependabot:

```yaml
on:
  pull_request_target:
    branches: [main]
    paths:
      - 'gradle/libs.versions.toml'
      - 'gradle/wrapper/gradle-wrapper.properties'

jobs:
  update-verification-metadata:
    if: github.event.pull_request.user.login == 'dependabot[bot]' && github.event.pull_request.head.repo.full_name == github.repository
    permissions:
      contents: read
    uses: Litote/ci/.github/workflows/gradle-verification.yml@<sha> # vX.Y.Z
    secrets:
      RELEASE_PLEASE_APP_ID: ${{ secrets.RELEASE_PLEASE_APP_ID }}
      RELEASE_PLEASE_APP_PRIVATE_KEY: ${{ secrets.RELEASE_PLEASE_APP_PRIVATE_KEY }}
```

A library that checks its ABI (Kotlin `abiValidation`) can let the bumps that only add to it go through: a new version
of a dependency can add a default method to an interface the library implements. `abi-tasks: updateKotlinAbi` updates the
dumps in the regeneration build, which then leaves out `abi-check-tasks` (`checkKotlinAbi` by default: it would run before
the update). A dump of `abi-dumps` (`**/api/**/*.api` by default) is committed with the verification metadata when its
diff only adds lines, and none of them declares an abstract member: such a member breaks the code that implements the
type. A removed, modified or moved line, or an abstract member, leaves the dump as it is: the ABI check of the CI fails,
and the bump needs a pull request with a review. An added enum entry or sealed subclass goes through, though it can
break an exhaustive `when` of the callers, and so does a member added to an open class, though it can clash with a
member of the same name in a subclass of the callers. `abi-check-tasks` goes with `abi-tasks` when these do not come
from the Kotlin Gradle plugin. The guard of the caller must allow the dumps:
`allowed-paths: ^(gradle/verification-metadata\.xml|([^/]+/)*api/([^/]+/)*[^/]+\.api)$`.

A version bump is a code change: a `pull_request_target` job that runs a build with the versions of a pull request runs their code, before any review. Such a job must have no secret and no write access, and must not write the Gradle cache (`cache-read-only: 'true'` on `setup-gradle`). It hands its result over with `upload-regenerated-files`, and a second job, which runs no build, commits it with `apply-regenerated-files` and `commit-via-api`. Secrets go to that second job only. That job checks out the base branch and only moves the index to the pull request head (`git fetch --depth 1 origin <head sha>`, then `git reset FETCH_HEAD`), so that the files of the pull request stay off its disk.

`dependabot-commit-guard.yml` closes a gap of the auto-merge: the approval of a Dependabot pull request survives its next commits. Make its check required, and call it on every pull request: a required check of a job skipped by the caller stays pending.

```yaml
  commit-guard:
    if: github.event_name == 'pull_request'
    permissions:
      contents: read
      pull-requests: read
    uses: Litote/ci/.github/workflows/dependabot-commit-guard.yml@<sha> # vX.Y.Z
    with:
      allowed-paths: ^gradle/verification-metadata\.xml$
```

`dependabot-auto-merge.yml` relies on the required checks of the ruleset: without them, a pull request is merged without waiting for the CI. It needs `allow_auto_merge` on the repository:

```yaml
on:
  pull_request_target:
    branches: [main]
    types: [opened, reopened]

jobs:
  auto-merge:
    if: github.event.pull_request.user.login == 'dependabot[bot]'
    permissions:
      contents: read
      pull-requests: read
    uses: Litote/ci/.github/workflows/dependabot-auto-merge.yml@<sha> # vX.Y.Z
    with:
      ecosystems: gradle,pub
      # optional: these dependencies stay manual
      exclude-dependencies: org.mongodb:*
    secrets:
      RELEASE_PLEASE_APP_ID: ${{ secrets.RELEASE_PLEASE_APP_ID }}
      RELEASE_PLEASE_APP_PRIVATE_KEY: ${{ secrets.RELEASE_PLEASE_APP_PRIVATE_KEY }}
```

The build must set `sonar.qualitygate.wait`, so that the analysis fails when the quality gate does.

`app-token` gives a token whose pushes, pull requests and merges trigger the workflows, unlike `GITHUB_TOKEN`. It is
limited to the current repository, with `contents: write` unless set otherwise:

```yaml
      - uses: Litote/ci/.github/actions/app-token@<sha> # vX.Y.Z
        id: app-token
        with:
          app-id: ${{ secrets.RELEASE_PLEASE_APP_ID }}
          private-key: ${{ secrets.RELEASE_PLEASE_APP_PRIVATE_KEY }}
          # optional: permission-contents (default write), permission-pull-requests (default none)
          permission-pull-requests: write

      - uses: Litote/ci/.github/actions/commit-via-api@<sha> # vX.Y.Z
        with:
          token: ${{ steps.app-token.outputs.token }}
```

`setup-terraform` runs `terraform init -lockfile=readonly`: commit `.terraform.lock.hcl`, with the hashes of every
platform that runs Terraform (`terraform providers lock -platform=linux_amd64 -platform=darwin_arm64`). The credentials of
the backend and of the providers are set up before it, as they differ between jobs. `aws-credentials` sets them up for
AWS, in a job with the `id-token: write` permission:

```yaml
      - uses: Litote/ci/.github/actions/aws-credentials@<sha> # vX.Y.Z
        with:
          role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
          aws-region: ${{ vars.AWS_REGION }}
          # optional: role-duration-seconds (default 3600)

      - uses: Litote/ci/.github/actions/setup-terraform@<sha> # vX.Y.Z
        with:
          state-bucket: ${{ vars.TF_STATE_BUCKET }}
```

With `backend: 'false'`, `setup-terraform` runs `terraform init -backend=false`: neither state nor credentials, enough
for `terraform validate`. A Dependabot pull request cannot read the secrets, so its plan is skipped: this job checks
in it, without AWS, that the lock file, the providers and the Terraform version of this repository agree with the
configuration, for a bump of the providers as for a bump of these actions. It needs no secret, and runs on every pull
request, those of forks included:

```yaml
  terraform-validate:
    name: Terraform validate
    runs-on: ubuntu-latest
    timeout-minutes: 10
    permissions:
      contents: read
    steps:
      - uses: actions/checkout@<sha> # vX.Y.Z
        with:
          persist-credentials: false

      - uses: Litote/ci/.github/actions/setup-terraform@<sha> # vX.Y.Z
        with:
          backend: 'false'

      - run: terraform validate
        working-directory: infra
```

The Terraform version is bumped here, in the `terraform-version` default: Dependabot does not update it, `pinned-versions.yml` does (see below).

`docker-publish` builds for `linux/amd64` and `linux/arm64` by default. The tags are rules of
[docker/metadata-action](https://github.com/docker/metadata-action#tags-input), which also sets the OCI labels; `latest`
is only added by a rule. A job that pushes needs `packages: write`:

```yaml
      - uses: Litote/ci/.github/actions/docker-publish@<sha> # vX.Y.Z
        with:
          image: ghcr.io/litote/my-app
          password: ${{ secrets.GITHUB_TOKEN }}
          build-args: VERSION_NAME=${{ steps.version.outputs.version }}
          tags: |
            type=semver,pattern={{version}},value=${{ steps.version.outputs.version }}
            type=semver,pattern={{major}}.{{minor}},value=${{ steps.version.outputs.version }}
            type=raw,value=latest
```

Without emulation, the target stages of the Dockerfile can only copy files: build them in stages that run on
`$BUILDPLATFORM`. A Dockerfile that runs commands in the target platforms needs `emulate: 'true'`, which sets up QEMU.
Its `version` output, to run the pushed image afterwards, is the tag of the rule with the highest
[priority](https://github.com/docker/metadata-action#priority-attribute), not the first rule: `semver` rules come
before `raw` ones by default. Set `priority=<n>` on the rule of the tag to run.

`setup-mkdocs` installs the versions of its own `requirements.txt`, hashed and generated from `requirements.in`
(`uv pip compile requirements.in --universal --generate-hashes -o requirements.txt`), so that a project keeps no
requirements file for its documentation site. Dependabot updates them here: a project gets them with the next release
of this repository. Each project keeps its build, and deploys the site with `deploy-pages` (see below):

```yaml
      - uses: Litote/ci/.github/actions/setup-mkdocs@<sha> # vX.Y.Z

      - name: Build the site
        run: mkdocs build --strict
```

To build a site locally with the same versions and hashes as the CI, a project installs the `requirements.txt` of the
action at the SHA its workflow pins, rather than keeping a copy, for instance in a `tools/install-docs.sh` script. It
follows the Dependabot updates of this repository with nothing to maintain (the `sed` expression works with GNU and BSD
sed):

```bash
sha=$(sed -n 's#.*Litote/ci/\.github/actions/setup-mkdocs@\([0-9a-f]\{40\}\).*#\1#p' .github/workflows/docs.yml | head -n 1)
python3 -m pip install --only-binary ':all:' --require-hashes \
  -r "https://raw.githubusercontent.com/Litote/ci/${sha}/.github/actions/setup-mkdocs/requirements.txt"
```

`upload-pages` uploads the site in the job that builds it, and `deploy-pages` deploys it in another one, so that the
job that builds the site has no write access. The artifact is named after the run attempt, since `actions/deploy-pages`
refuses two artifacts of the same name in a run: the name goes from one job to the other through a job output, which
stays right when only the deployment runs again. The artifact is kept for one day: after that, the build has to run
again too. `upload-pages` leaves out the hidden files:

```yaml
  build:
    runs-on: ubuntu-latest
    permissions:
      contents: read
    outputs:
      artifact-name: ${{ steps.upload.outputs.artifact-name }}
    steps:
      # checkout and build of the site

      - id: upload
        uses: Litote/ci/.github/actions/upload-pages@<sha> # vX.Y.Z
        with:
          path: build/site

  deploy:
    needs: build
    runs-on: ubuntu-latest
    permissions:
      actions: read
      pages: write
      id-token: write
    environment:
      name: github-pages
      url: ${{ steps.deployment.outputs.page_url }}
    steps:
      - id: deployment
        uses: Litote/ci/.github/actions/deploy-pages@<sha> # vX.Y.Z
        with:
          artifact-name: ${{ needs.build.outputs.artifact-name }}
```

In a single job, `path` uploads the site first, with `upload-pages`. The job needs the same permissions and environment
as `deploy`, and `contents: read` for the checkout of a private repository:

```yaml
      - id: deployment
        uses: Litote/ci/.github/actions/deploy-pages@<sha> # vX.Y.Z
        with:
          path: build/dokka/html
```

`setup-node` installs the Node.js version of `.nvmrc` (`node-version-file`), and keeps the npm cache keyed on the lock
files of `cache-dependency-path`, one per line, or on the lock file at the root of the repository by default. With
`cache: ''`, no cache is kept. Dependabot updates the Node.js setup action here, once for every project:

```yaml
      - uses: Litote/ci/.github/actions/setup-node@<sha> # vX.Y.Z
        with:
          cache-dependency-path: |
            ui/package-lock.json
            web/package-lock.json
```

`setup-graalvm` replaces `setup-gradle` in a job that compiles a native image: GraalVM CE 25 by default, and the
same Gradle cache settings. native-image compiles for the platform of the runner, so the job runs on the architecture
of the target, such as `ubuntu-24.04-arm` for an arm64 Lambda function. `check-native-arch` then makes the job fail
rather than deploy binaries that cannot start. Dependabot updates the GraalVM setup action here, once for every project:

```yaml
  build-native:
    runs-on: ubuntu-24.04-arm
    steps:
      - uses: actions/checkout@<sha> # vX.Y.Z
        with:
          persist-credentials: false

      - uses: Litote/ci/.github/actions/setup-graalvm@<sha> # vX.Y.Z
        with:
          cache-encryption-key: ${{ secrets.GRADLE_ENCRYPTION_KEY }}

      - name: Compile native image
        run: ./gradlew :lambda:packageNative

      - uses: Litote/ci/.github/actions/check-native-arch@<sha> # vX.Y.Z
        with:
          working-directory: lambda/build/native/nativeCompile
          binaries: bootstrap libaws-crt-jni.so
```

`install-mcp-publisher` downloads `mcp-publisher` for the OS (Linux or macOS) and the architecture of the runner, and
checks with cosign that it was built by the release workflow of
[modelcontextprotocol/registry](https://github.com/modelcontextprotocol/registry), at the tag of the version. The
binary is put on the `PATH`, outside the workspace, to validate the `server.json` of a project in its CI, and to
publish it in its release workflow:

```yaml
      - uses: Litote/ci/.github/actions/install-mcp-publisher@<sha> # vX.Y.Z

      - name: Validate server.json
        run: mcp-publisher validate server.json
```

The `mcp-publisher` version is bumped here, in the `version` default: Dependabot does not update it, `pinned-versions.yml` does.

`update-versions.yml` updates the versions that Dependabot does not follow, such as a tool downloaded by a Dockerfile,
in a pull request whose CI tests them. The script of the caller knows the files: it changes them, and prints one line
per change, such as `resvg 0.50.0 → 0.51.0`. It sources `$UPDATE_VERSIONS_LIB`, whose `latest_release <repository>`
gives the tag of the highest stable release of a GitHub repository published `cooldown-days` ago at least (7 by
default), as with the cooldown of Dependabot: a release published since does not hold it back. `newer <version>
<current>` compares two versions. On the default branch, the changes are committed on top of it, and the pull request
of the branch is opened or updated; it is left as it is when it already has them, and closed when there is nothing left
to change. On a pull request, the changes are only shown, which checks the script. The commit and the pull request use
a GitHub App token, so that the CI runs on them:

```yaml
on:
  schedule:
    - cron: '17 6 * * 1'
  workflow_dispatch:
  pull_request:
    branches: [main]
    paths:
      - .github/scripts/update-versions.sh

permissions: {}

jobs:
  update-versions:
    permissions:
      contents: read
    uses: Litote/ci/.github/workflows/update-versions.yml@<sha> # vX.Y.Z
    with:
      script: .github/scripts/update-versions.sh
      # the files the script may change, committed to the pull request
      paths: Dockerfile native/Dockerfile
      # optional: branch (default update-versions), title, cooldown-days (default 7)
    secrets:
      RELEASE_PLEASE_APP_ID: ${{ secrets.RELEASE_PLEASE_APP_ID }}
      RELEASE_PLEASE_APP_PRIVATE_KEY: ${{ secrets.RELEASE_PLEASE_APP_PRIVATE_KEY }}
```

The token of the pull request cannot change the workflows: keep the versions out of `.github/workflows`.

In this repository, `pinned-versions.yml` calls it with `.github/scripts/update-pinned-versions.sh`, which bumps the
tools pinned in the input defaults of the composite actions (Terraform, `mcp-publisher`). A project gets them with the
next release of these actions, through its own Dependabot update. A tool pinned in the default of an input is added to
this script, and its action to `paths`.

`zizmor.yml` takes an optional `config` input, the path of a zizmor configuration file.

A check of a reusable workflow is named `<caller job> / <called job>`, for example `zizmor / zizmor`.
Required status checks must use that name.
