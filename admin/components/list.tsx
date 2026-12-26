import Link from "next/link";

/** ?view=&q=&from= for the list pages. */
export interface ListQuery { view: string; q: string; from: number }

export function readQuery(params: Record<string, string | string[] | undefined>, views: string[]): ListQuery {
  const one = (name: string) => (typeof params[name] === "string" ? (params[name] as string) : "");
  const from = Number(one("from"));
  return { view: views.includes(one("view")) ? one("view") : views[0], q: one("q").slice(0, 100), from: Number.isInteger(from) && from > 0 ? from : 0 };
}

const link = (path: string, q: Partial<ListQuery>) => {
  const p = new URLSearchParams();
  if (q.view) p.set("view", q.view);
  if (q.q) p.set("q", q.q);
  if (q.from) p.set("from", String(q.from));
  return `${path}?${p}`;
};

export function Tabs({ path, views, query }: { path: string; views: [string, string][]; query: ListQuery }) {
  return (
    <nav className="tabs" aria-label="Show">
      {views.map(([id, name]) => <Link key={id} href={link(path, { view: id, q: query.q })} aria-current={id === query.view ? "page" : undefined}>{name}</Link>)}
    </nav>
  );
}

export function Search({ path, query, hint }: { path: string; query: ListQuery; hint: string }) {
  return (
    <form className="search" action={path} role="search">
      {query.view && <input type="hidden" name="view" value={query.view} />}
      <input type="search" name="q" defaultValue={query.q} placeholder={hint} aria-label={hint} key={query.q} />
      <button className="button plain">Search</button>
    </form>
  );
}

export function Pager({ path, query, total, page }: { path: string; query: ListQuery; total: number; page: number }) {
  if (total <= page && query.from === 0) return null;
  return (
    <div className="pager">
      {query.from > 0 ? <Link className="button plain" href={link(path, { ...query, from: Math.max(0, query.from - page) })}>Newer</Link> : <span />}
      <span className="soft num">{Math.min(query.from + 1, total)} to {Math.min(query.from + page, total)} of {total}</span>
      {query.from + page < total ? <Link className="button plain" href={link(path, { ...query, from: query.from + page })}>More</Link> : <span />}
    </div>
  );
}
