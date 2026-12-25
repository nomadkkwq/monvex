/** Public payment page for a request. Uses the current origin so links work on any deployment. */
export function payUrl(publicId: string, origin?: string): string {
  const base = origin ?? (typeof window === "undefined" ? "" : window.location.origin);
  return `${base}/pay/?id=${encodeURIComponent(publicId)}`;
}
