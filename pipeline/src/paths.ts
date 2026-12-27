import { fileURLToPath } from "node:url";

const repoPath = (path: string) => fileURLToPath(new URL(`../../${path}`, import.meta.url));

export const CATALOG_PATH = repoPath("shared/catalog/catalog.json");
export const CATALOG_LOCK_PATH = repoPath("shared/catalog/catalog.lock.json");
export const SCHEDULES_DIR = repoPath("shared/schedules");

// The copies bundled in the app.
export const APP_CATALOG_PATH = repoPath("ios/Packages/Catalog/Sources/Catalog/Resources/catalog.json");
export const APP_SCHEDULES_DIR = repoPath("ios/Packages/NowPlayingResolver/Sources/NowPlayingResolver/Resources");
