/** Line icons for the phone's bottom bar, drawn on a 24 grid. */
const PATHS = {
  papers: "M6 3h9l4 4v14H6zM15 3v4h4M9.500 12h6M9.500 16h6",
  add: "M12 16V4M7.500 8.500L12 4l4.500 4.500M4 15v5h16v-5",
  admin: "M4 5h16v14H4zM4 9.500h16M9.500 9.500V19",
  out: "M14 4H5v16h9M10 12h10M16.500 8.500L20 12l-3.500 3.500",
} as const;

export type IconName = keyof typeof PATHS;

export const Icon = ({ name }: { name: IconName }) => (
  <svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d={PATHS[name]} /></svg>
);
