import type { Metadata } from "next";
import type { ReactNode } from "react";

import { AppProviders } from "@/components/providers";

export const metadata: Metadata = {
  title: { default: "Dashboard", template: "%s · MONVEX dashboard" },
  robots: { index: false, follow: false },
};

export default function DashboardRootLayout({ children }: { children: ReactNode }) {
  return <AppProviders>{children}</AppProviders>;
}
