# Docker packaging status

**The backend Docker deployment is not verified and is not the recommended source-delivery startup route.** Use [local developer setup](developer_setup.md) with the [database guide](database_setup.md).

## Findings and decision

The [Dockerfile](../digigym_backend/digigym_backend_server/Dockerfile) expects a build context rooted at `digigym_backend/`. It copies only `digigym_backend_server`, but that package depends on the sibling `digigym_nutrition` and `digigym_workout` packages through relative paths. Those directories and workspace entries are missing from the image recipe, so the current dependency-resolution step is incomplete.

The smallest candidate correction is to copy both sibling packages and include all three server-side packages in the temporary workspace. The existing workspace should not be replaced or rearranged. This correction also needs an actual locked-dependency build and container/runtime verification before being advertised as supported.

The recipe copies its configuration directory into the image. No context-level `.dockerignore` is currently provided. A checkout containing private `passwords.yaml`, local database directories, or other private configuration must not be used as a build context for this recipe. A future packaging review must exclude private/runtime files and provide secrets at runtime rather than bake them into an image.

During Stage 2, the Docker CLI/Desktop installation was found but a read-only version check could not reach a Docker daemon. Docker was not started, no image or container was built, and no volumes or services were changed. The Dockerfile and Compose configuration were therefore left unchanged, with this limitation recorded instead of claiming deployment success.

## Before Docker can become a supported option

1. Correct the two package copies and minimal workspace entries while retaining existing dependency versions and generated contracts.
2. Exclude private configuration, signing files, `.serverpod` data, generated output, and backups from the build context. Review the runtime configuration-copy step.
3. Build in a disposable environment; verify dependency resolution, native runtime libraries, entry point, and protocol/schema compatibility.
4. Run only against an isolated database and synthetic account data; confirm configuration is supplied without embedded secrets.
5. Document startup, networking, data-volume ownership and backup behavior after that rehearsal succeeds.

These are future verification steps, not authorization to run containers or migrate any current database. The legacy Compose file describes database services only; its existence is not evidence that the full DigiGym application is container-ready.
