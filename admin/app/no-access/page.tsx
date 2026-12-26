import { signOut } from "@/app/actions";

export const metadata = { title: "No access" };

export default function NoAccess() {
  return (
    <main className="door">
      <h1>This account is not an administrator</h1>
      <p>You are signed in, but this account may not see anything here.</p>
      <form action={signOut}><button className="button">Sign out</button></form>
    </main>
  );
}
