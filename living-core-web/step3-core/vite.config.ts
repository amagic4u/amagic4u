import { defineConfig } from "vitest/config";

// mode "artifact": single JS bundle (no lazy chunks) for hosts that serve a page plus a few supporting files.
export default defineConfig(({ mode }) => ({
  // Relative base so the build works from any sub-path (static hosting, file server, artifact host).
  base: "./",
  build: {
    target: "es2022",
    sourcemap: false,
    chunkSizeWarningLimit: 4096,
    assetsInlineLimit: 0,
    outDir: mode === "artifact" ? "dist-artifact" : "dist",
    ...(mode === "artifact"
      ? { rolldownOptions: { output: { inlineDynamicImports: true, entryFileNames: "app.js" } } }
      : {}),
  },
  server: { host: true },
  preview: { host: true },
  test: {
    include: ["tests/unit/**/*.test.ts"],
    environment: "node",
  },
}));
