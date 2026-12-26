import { markFixed } from "@/app/actions";
import { ActionForm } from "@/components/forms";
import { ago, count, day, size } from "@/lib/format";
import { serverHealth, type Home } from "@/lib/health";
import { CHECK_REASONS } from "@/lib/payments";
import { call } from "@/lib/supabase";

export const metadata = { title: "Health" };

interface AppError { fingerprint: string; kind: string; place: string; fatal: boolean; app_version: string; os: string; first_seen: string; last_seen: string; times: number; fixed_in: string | null; fixed_at: string | null }
interface Health { errors: AppError[]; refused_7d: Record<string, number>; check_reasons_30d: Record<string, number>; database_bytes: number }

const REFUSED: Record<string, string> = { network_hour: "Too many from one network in an hour", install_hour: "Too many on one phone in an hour", install_day: "Too many on one phone in a day" };
const MODE = { off: "Switched off", shadow: "Trial: looks, but approves nothing", on: "On" };
const FREE_DATABASE = 500 * 1024 * 1024;

export default async function HealthPage() {
  const [h, home, server] = await Promise.all([call<Health>("admin_health"), call<Home>("admin_home"), serverHealth()]);
  const open = h.errors.filter((e) => !e.fixed_at);
  const fixed = h.errors.filter((e) => e.fixed_at);
  const reasons = Object.entries(h.check_reasons_30d).sort((a, b) => b[1] - a[1]);
  const refused = Object.entries(h.refused_7d).sort((a, b) => b[1] - a[1]);
  const off = home.checker.mode === "off";
  const seen = home.checker.last_seen_at;
  const late = !seen || Date.parse(home.generated_at) - Date.parse(seen) > 15 * 60_000;
  return (
    <>
      <h1>Health</h1>
      <section>
        <h2>The app&apos;s server, asked just now</h2>
        {!server.configured ? <p>APP_SERVER_URL is not set, so the server cannot be checked.</p> : (
          <dl className="facts num">
            {server.probes.map((p) => <Row key={p.name} name={p.name}><span className={`tag ${p.ok ? "good" : "bad"}`}>{p.ok ? "Working" : "Not working"}</span> {p.detail}, {(p.ms / 1000).toFixed(1)} s</Row>)}
            <Row name="Locked papers">{server.selling === null ? "Unknown" : server.selling ? "On: paid papers need the unlock" : "Off: every paper is open to everyone"}</Row>
            <Row name="Database"><span className="tag good">Working</span> {size(h.database_bytes)} used{h.database_bytes > FREE_DATABASE * 0.8 && ". Supabase's free plan stops at 500 MB."}</Row>
          </dl>
        )}
      </section>
      <section>
        <h2>Payment checker</h2>
        <dl className="facts num">
          <Row name="Mode">{MODE[home.checker.mode]}</Row>
          <Row name="Last seen"><span className={`tag ${off ? "" : late ? "bad" : "good"}`}>{ago(seen, Date.parse(home.generated_at))}</span></Row>
          <Row name="Approved by it, 24 hours">{home.checker.automatic_24h} of at most {home.checker.daily_limit}</Row>
        </dl>
        {reasons.length > 0 && <><h3>Why it left payments to you, 30 days</h3><Counts rows={reasons.map(([r, n]) => [CHECK_REASONS[r] ?? r, n])} /></>}
      </section>
      <section>
        <h2>Errors in the app</h2>
        {open.length === 0 ? <p className="clear">No open errors.</p> : open.map((e) => (
          <div key={e.fingerprint}>
            <p><strong>{e.kind}</strong> {e.fatal && <span className="tag bad">Breaks the screen</span>} <span className="soft">{count(e.times, "time")}, last {ago(e.last_seen)} in version {e.app_version}, first {day(e.first_seen)}</span></p>
            <code>{e.place || "No place in our code"}</code>
            <ActionForm action={markFixed} button="Mark as fixed" tone="plain"><input type="hidden" name="id" value={e.fingerprint} /></ActionForm>
          </div>
        ))}
        {fixed.length > 0 && <details className="more"><summary>{count(fixed.length, "fixed error")}</summary>{fixed.map((e) => <p key={e.fingerprint}>{e.kind}, fixed after version {e.fixed_in}. <code>{e.place.split("\n")[0]}</code></p>)}</details>}
      </section>
      <section>
        <h2>Refused downloads, 7 days</h2>
        {refused.length === 0 ? <p className="soft">None.</p> : <Counts rows={refused.map(([r, n]) => [REFUSED[r] ?? r, n])} />}
      </section>
    </>
  );
}

const Row = ({ name, children }: { name: string; children: React.ReactNode }) => <><dt>{name}</dt><dd>{children}</dd></>;
const Counts = ({ rows }: { rows: [string, number][] }) => <table><tbody className="num">{rows.map(([r, n]) => <tr key={r}><td>{r}</td><td className="r">{n}</td></tr>)}</tbody></table>;
