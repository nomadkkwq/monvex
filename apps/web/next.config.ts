import path from "node:path";
import type { NextConfig } from "next";

const config: NextConfig = {
  // Every page is pre-rendered to static HTML in out/; the dashboard hydrates and talks to the FastAPI backend.
  output: "export",
  trailingSlash: true,
  reactStrictMode: true,
  poweredByHeader: false,
  images: { unoptimized: true },
  // CSS is small (~4 KB gzip per page): inlining it removes render-blocking stylesheet round trips.
  experimental: { inlineCss: true },
  // The repository root has its own lockfile (legacy Expo app); this app is self-contained.
  turbopack: { root: path.resolve(__dirname) },
  outputFileTracingRoot: path.resolve(__dirname),
};

export default config;
