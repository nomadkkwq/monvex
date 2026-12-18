/** MONVEX mark: a stylised "M" made of two rising strokes on an accent tile. Pure SVG, no image request. */
export function Logo({ size = 28 }: { size?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 32 32" aria-hidden="true" focusable="false">
      <rect width="32" height="32" rx="9" fill="#FF5B37" />
      <path
        d="M8 22V11.5c0-.9 1.1-1.3 1.7-.6L16 18l6.3-7.1c.6-.7 1.7-.3 1.7.6V22"
        fill="none"
        stroke="#160604"
        strokeWidth="3"
        strokeLinecap="round"
        strokeLinejoin="round"
      />
    </svg>
  );
}
