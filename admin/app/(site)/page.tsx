import Link from "next/link";
import { count, day, money, when } from "@/lib/format";
import { serverHealth, tasks, type Home } from "@/lib/health";
import { call } from "@/lib/supabase";

export default async function HomePage() {
  const [home, server] = await Promise.all([call<Home>("admin_home"), serverHealth()]);
  const list = tasks(home, server);
  const p = home.payments;
  return (
    <>
      <section>
        <h1>{list.length ? "What needs you" : "Home"}</h1>
        {list.length === 0 ? <p className="clear">Nothing needs you right now.</p> : (
          <ul className="tasks">
            {list.map((t) => <li key={t.text}><Link href={t.href} className={t.urgent ? "urgent" : ""}><strong>{t.text}</strong><em>Open</em><span>{t.detail}</span></Link></li>)}
          </ul>
        )}
      </section>

      <section className="charts" aria-label="Last 30 days">
        <Chart title="Sales, last 30 days" total={money(p.earned_30d)} days={home.days.map((d) => [d.day, d.earned, money(d.earned)])}
          note={`${count(p.sold_30d, "sale")}${p.automatic_30d ? `, ${p.automatic_30d} approved automatically` : ""}${p.refunded_30d ? `, ${money(p.refunded_30d)} refunded` : ""}`} />
        <Chart title="New students" total={sum(home, "students")} days={home.days.map((d) => [d.day, d.students, count(d.students, "student")])}
          note={`${home.students.new_7d} in the last 7 days`} />
        <Chart title="Downloads" total={sum(home, "downloads")} days={home.days.map((d) => [d.day, d.downloads, count(d.downloads, "download")])}
          note={`${home.downloads.allowed_24h} in the last 24 hours`} />
      </section>

      <section>
        <h2>Altogether</h2>
        <dl className="facts num">
          <dt>Earned</dt><dd>{money(p.earned_total)} from {count(p.sold_total, "sale")}, refunds taken off</dd>
          <dt>Students with an account</dt><dd>{home.students.total.toLocaleString("en-US")}. Free papers need no account, so more people may be using the app.</dd>
          <dt>Students with everything unlocked</dt><dd>{home.students.with_access.toLocaleString("en-US")}{home.students.free_access > 0 && `, ${home.students.free_access} of them for free`}</dd>
          <dt>In the app</dt><dd>{count(home.content.papers, "paper")}, {home.content.free_papers} free, and notes for {count(home.content.notes, "subject")}{home.content.hidden > 0 && `. ${home.content.hidden} hidden`}</dd>
        </dl>
        <p className="soft small">Read {when(home.generated_at)}. Days are Ethiopian days.</p>
      </section>
    </>
  );
}

const sum = (h: Home, key: "students" | "downloads") => h.days.reduce((n, d) => n + d[key], 0).toLocaleString("en-US");

function Chart({ title, total, note, days }: { title: string; total: string; note: string; days: [string, number, string][] }) {
  const top = Math.max(1, ...days.map((d) => d[1]));
  return (
    <div className="chart">
      <h2>{title}</h2>
      <p className="big num">{total}</p>
      <p className="soft">{note}</p>
      <div className="bars" role="img" aria-label={`${title}: ${total}. Best day ${days.reduce((a, b) => (b[1] > a[1] ? b : a))[2]}.`}>
        {days.map(([d, n, tip]) => <i key={d} data-tip={`${day(d)}: ${tip}`} style={{ "--h": n ? `max(3px, ${(n / top) * 100}%)` : "0" } as React.CSSProperties} />)}
      </div>
      <div className="ends"><span>{day(days[0][0])}</span><span>Today</span></div>
    </div>
  );
}
