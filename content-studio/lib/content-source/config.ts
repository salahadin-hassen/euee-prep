/**
 * Which content source this deployment uses, from server environment
 * variables (docs/content-pipeline.md). Nothing here is NEXT_PUBLIC_, so none
 * of it is ever sent to the browser.
 *
 *   CONTENT_SOURCE_MODE          disabled (default) | local | github
 *   CONTENT_SOURCE_REPOSITORY    owner/name, recorded as the source identity
 *   CONTENT_SOURCE_LOCAL_PATH    local mode: absolute path of a clone
 *   GITHUB_APP_ID, GITHUB_APP_INSTALLATION_ID, GITHUB_APP_PRIVATE_KEY
 *                                github mode, preferred: a GitHub App with
 *                                Contents: read on that repository only
 *   CONTENT_SOURCE_TOKEN         github mode, alternative outside production:
 *                                a fine-grained token with Contents: read on
 *                                that repository (refused when VERCEL_ENV is
 *                                production)
 *
 * Unset means disabled: the studio works exactly as before, and nothing
 * contacts GitHub.
 */
import { ContentSourceError } from "./errors.ts";
import { gitHubAppTokenSource } from "./github-app-token.ts";
import { GitHubProvider, parseRepository, staticTokenSource, type TokenSource } from "./github-provider.ts";
import { LocalGitProvider } from "./local-git-provider.ts";
import type { ContentSourceProvider } from "./provider.ts";

type Env = Record<string, string | undefined>;

export type ContentSourceMode = "disabled" | "local" | "github";

export interface ContentSourceStatus {
  mode: ContentSourceMode;
  repository: string | null;
  /** Which credential kind github mode uses; never the credential itself. */
  credential: "github_app" | "token" | null;
}

export interface ConfiguredSource {
  status: ContentSourceStatus;
  provider: ContentSourceProvider;
  repository: string;
}

export function contentSourceMode(env: Env = process.env): ContentSourceMode {
  const mode = env.CONTENT_SOURCE_MODE;
  return mode === "local" || mode === "github" ? mode : "disabled";
}

/** What an admin page may show about the configuration. Never throws. */
export function contentSourceStatus(env: Env = process.env): ContentSourceStatus {
  const mode = contentSourceMode(env);
  const repository = env.CONTENT_SOURCE_REPOSITORY ?? null;
  let credential: ContentSourceStatus["credential"] = null;
  if (mode === "github") {
    credential = env.GITHUB_APP_ID && env.GITHUB_APP_INSTALLATION_ID && env.GITHUB_APP_PRIVATE_KEY
      ? "github_app"
      : env.CONTENT_SOURCE_TOKEN ? "token" : null;
  }
  return { mode, repository: mode === "disabled" ? null : repository, credential };
}

export interface SourceOverrides {
  fetch?: typeof fetch;
}

export function configuredContentSource(env: Env = process.env, overrides: SourceOverrides = {}): ConfiguredSource {
  const status = contentSourceStatus(env);
  if (status.mode === "disabled") {
    throw new ContentSourceError("not_configured", "No content source is configured for this deployment.");
  }
  const repository = env.CONTENT_SOURCE_REPOSITORY ?? "";
  const { owner, repo } = parseRepository(repository);

  if (status.mode === "local") {
    // A hosted deployment has no clone to read, and a misconfiguration there
    // should fail loudly rather than read whatever path it was given.
    if (env.VERCEL || env.VERCEL_ENV) {
      throw new ContentSourceError("not_configured", "The local content source is for local development only.");
    }
    const root = env.CONTENT_SOURCE_LOCAL_PATH ?? "";
    return { status, repository, provider: new LocalGitProvider({ root }) };
  }

  let token: TokenSource;
  if (status.credential === "github_app") {
    token = gitHubAppTokenSource({
      appId: env.GITHUB_APP_ID!,
      installationId: env.GITHUB_APP_INSTALLATION_ID!,
      privateKeyPem: env.GITHUB_APP_PRIVATE_KEY!,
      repository: repo,
      fetch: overrides.fetch,
    });
  } else if (status.credential === "token") {
    // A static token never expires by itself and is not narrowed per request,
    // so production must use the GitHub App; tokens are for preview and local
    // testing only (docs/content-pipeline.md, "Connecting a GitHub App").
    if (env.VERCEL_ENV === "production") {
      throw new ContentSourceError("not_configured", "Production reads the content repository through the GitHub App only.");
    }
    token = staticTokenSource(env.CONTENT_SOURCE_TOKEN!);
  } else {
    throw new ContentSourceError("not_configured", "GitHub mode needs a GitHub App or a read-only token.");
  }
  return { status, repository, provider: new GitHubProvider({ owner, repo, token, fetch: overrides.fetch }) };
}
