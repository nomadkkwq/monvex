import type { MetadataRoute } from "next";

export const dynamic = "force-static";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "MONVEX",
    short_name: "MONVEX",
    description: "Non-custodial multi-chain crypto wallet — web dashboard",
    start_url: "/app/",
    display: "standalone",
    background_color: "#070809",
    theme_color: "#070809",
    icons: [{ src: "/icon.svg", sizes: "any", type: "image/svg+xml" }],
  };
}
