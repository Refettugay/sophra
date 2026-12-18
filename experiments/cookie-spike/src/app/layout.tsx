import type { Metadata } from "next";
import "./globals.css";

const label = process.env.NEXT_PUBLIC_SPIKE_LABEL || "?";

export const metadata: Metadata = {
  title: `Cookie spike ${label}`,
  description: "Cross-subdomain Supabase cookie sharing test.",
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en">
      <body className={`spike-${label.toLowerCase()}`}>{children}</body>
    </html>
  );
}
