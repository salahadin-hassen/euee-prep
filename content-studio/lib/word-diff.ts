export interface DiffPart { text: string; kind: "same" | "out" | "in" }

const MAX_CELLS = 4_000_000;

/** Which words went and which came, so a one-word fix in a long passage can be seen. */
export function wordDiff(before: string, after: string): DiffPart[] {
  const a = before.split(/(\s+)/), b = after.split(/(\s+)/);
  const parts: DiffPart[] = [];
  const add = (text: string, kind: DiffPart["kind"]) => {
    if (!text) return;
    const last = parts.at(-1);
    if (last?.kind === kind) last.text += text;
    else parts.push({ text, kind });
  };
  if (a.length * b.length > MAX_CELLS) {
    add(before, "out");
    add(after, "in");
    return parts;
  }
  // Longest common run of words, from the end.
  const width = b.length + 1;
  const len = new Uint32Array((a.length + 1) * width);
  for (let i = a.length - 1; i >= 0; i--) {
    for (let j = b.length - 1; j >= 0; j--) {
      len[i * width + j] = a[i] === b[j] ? len[(i + 1) * width + j + 1] + 1 : Math.max(len[(i + 1) * width + j], len[i * width + j + 1]);
    }
  }
  let i = 0, j = 0;
  while (i < a.length || j < b.length) {
    if (i < a.length && j < b.length && a[i] === b[j]) { add(a[i], "same"); i++; j++; }
    else if (j >= b.length || (i < a.length && len[(i + 1) * width + j] >= len[i * width + j + 1])) add(a[i++], "out");
    else add(b[j++], "in");
  }
  return parts;
}
