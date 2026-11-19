import { defineConfig } from "vite";
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
// 同じコミット上の未コミット変更も識別できるよう、実際のソースを併記する。
const hash = createHash("sha256");
function sources(dir) {
  for (const entry of readdirSync(dir, { withFileTypes: true }).sort((a, b) =>
    a.name.localeCompare(b.name),
  )) {
    const path = join(dir, entry.name);
    if (entry.isDirectory()) sources(path);
    else {
      hash.update(path);
      hash.update(readFileSync(path));
    }
  }
}
sources("src");
let commit = "local-development";
try {
  commit = execFileSync("git", ["rev-parse", "HEAD"], {
    encoding: "utf8",
  }).trim();
} catch {
  /* Gitのない配布環境はソースハッシュで識別する。 */
}
export default defineConfig({
  define: {
    __BUILD_ID__: JSON.stringify(
      `${commit}:${hash.digest("hex").slice(0, 16)}`,
    ),
  },
});
