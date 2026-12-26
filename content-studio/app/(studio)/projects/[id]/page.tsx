import { redirect, notFound } from "next/navigation";
import Link from "next/link";
import { createClient } from "@/lib/supabase/server";
import { canAccessAdminSurface, type AppRole } from "@/lib/auth/roles";
import { friendlyStatus } from "@/lib/status";
import { must } from "@/lib/supabase/must";
import { UUID, inScope } from "@/lib/review-queue";
import { InviteForm } from "./invite-form";
import { RevokeButton } from "./revoke-button";
import { ExportButton } from "./export-button";
import { PublishButton } from "./publish-button";
import { approveProject } from "../../_actions/approval";
import { ImportQuestionsForm } from "./import-questions-form";
import { SourcePanel } from "./source-panel";

export const dynamic = "force-dynamic";

interface ProjectRow {
  id: string;
  title: string;
  exam_year: number;
  subject: string;
  stream: string;
  status: string;
  created_by: string;
}

interface MemberRow {
  user_id: string;
  role: string;
}

interface AssignmentRow {
  id: string;
  reviewer_id: string;
  start_order_index: number | null;
  end_order_index: number | null;
  status: string;
  revoked_at: string | null;
}

interface QuestionSummary {
  id: string;
  order_index: number;
  question_text: string;
  status: string;
  flag_note: string | null;
}

export default async function PaperDetailPage({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{ ok?: string; error?: string }>;
}) {
  const { id } = await params;
  const notice = await searchParams;

  if (!UUID.test(id)) notFound();

  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");

  const profile = must(await supabase.from("profiles").select("role").eq("id", user.id).maybeSingle());
  const role = (profile?.role || "pending") as AppRole;
  const isAdmin = canAccessAdminSurface(role);

  const project = must(await supabase
    .from("projects")
    .select("id, title, exam_year, subject, stream, status, created_by")
    .eq("id", id)
    .maybeSingle());

  if (!project) notFound();
  const typed = project as ProjectRow;

  const [memberResult, questionResult, assignmentResult, reviewerResult] = await Promise.all([
    supabase
      .from("project_members")
      .select("user_id, role")
      .eq("project_id", id)
      .order("assigned_at", { ascending: true }),
    supabase
      .from("questions")
      .select("id, order_index, question_text, status, flag_note")
      .eq("project_id", id)
      .order("order_index", { ascending: true }),
    isAdmin
      ? supabase
          .from("review_assignments")
          .select("id, reviewer_id, start_order_index, end_order_index, status, revoked_at")
          .eq("project_id", id)
          .order("assigned_at", { ascending: true })
      : null,
    isAdmin
      ? supabase.from("profiles").select("id, display_name, role").order("display_name", { ascending: true })
      : null,
  ]);
  const members = (must(memberResult) ?? []) as MemberRow[];
  const questions = (must(questionResult) ?? []) as QuestionSummary[];
  const people = (reviewerResult ? must(reviewerResult) ?? [] : []) as { id: string; display_name: string | null; role: string }[];
  const nameById = new Map(people.map((person) => [person.id, person.display_name]));
  const assignments = (assignmentResult ? must(assignmentResult) ?? [] : []) as AssignmentRow[];
  const reviewerList = people.filter((person) => person.role === "reviewer");

  const totalQuestions = questions.length;
  const verifiedQuestions = questions.filter((q) => q.status === "verified").length;
  const flaggedList = questions.filter((q) => q.status === "flagged");
  const uncheckedCount = totalQuestions - verifiedQuestions - flaggedList.length;

  const hasQuestions = totalQuestions > 0;
  const closed = typed.status === "approved" || typed.status === "exported" || typed.status === "archived";

  return (
    <main className="content">
      <div className="paper-header">
        <Link className="back-link" href="/projects">Papers</Link>
        <h1>{typed.title}</h1>
        <div className="paper-meta">
          {typed.subject} &middot; EC {typed.exam_year} &middot;{" "}
          {typed.stream === "natural_science" ? "Natural Science" : "Social Science"}
          <span className="badge" style={{ marginLeft: 12 }}>
            {friendlyStatus(typed.status)}
          </span>
        </div>
      </div>

      {notice.ok && <p className="success" role="status">{notice.ok}</p>}
      {notice.error && <p className="error" role="alert">{notice.error}</p>}

      {hasQuestions && (
        <div className="qa-stats">
          <div className="qa-stat">
            <span className="qa-stat-value">{totalQuestions}</span>
            <span className="qa-stat-label">Questions</span>
          </div>
          <div className="qa-stat">
            <span className="qa-stat-value">{verifiedQuestions} / {totalQuestions}</span>
            <span className="qa-stat-label">Verified</span>
          </div>
          <div className="qa-stat">
            <span className="qa-stat-value">{uncheckedCount}</span>
            <span className="qa-stat-label">Unchecked</span>
          </div>
          {flaggedList.length > 0 && (
            <div className="qa-stat qa-stat--flagged">
              <span className="qa-stat-value">{flaggedList.length}</span>
              <span className="qa-stat-label">Flagged</span>
            </div>
          )}
          {isAdmin && typed.status === "ready_for_approval" && (
            <div className="qa-stat">
              <form action={approveProject}>
                <input type="hidden" name="project_id" value={typed.id} />
                <button className="button button-sm" type="submit">Approve</button>
              </form>
            </div>
          )}
          {isAdmin && typed.status === "approved" && (
            <div className="qa-stat">
              <ExportButton projectId={typed.id} />
            </div>
          )}
          {isAdmin && typed.status === "approved" && (
            <div className="qa-stat">
              <PublishButton projectId={typed.id} />
            </div>
          )}
        </div>
      )}

      {hasQuestions && !closed && (
        <div className="paper-actions">
          <Link className="button" href={`/projects/${id}/review`}>
            Review questions {"\u2192"}
          </Link>
        </div>
      )}

      {isAdmin && !hasQuestions && (
        <ImportQuestionsForm projectId={typed.id} />
      )}

      {isAdmin && flaggedList.length > 0 && (
        <section className="panel panel--flagged">
          <div className="panel-head">
            <h2>Issues ({flaggedList.length})</h2>
          </div>
          {flaggedList.map((q) => (
            <div className="question-row question-row--flagged" key={q.id}>
              <div className="question-row-info">
                <Link className="question-row-link" href={`/projects/${id}/review?q=${q.order_index + 1}`}>
                  Q{q.order_index + 1}
                </Link>
                <span className="question-row-text">
                  {q.question_text.length > 80 ? q.question_text.slice(0, 80) + "..." : q.question_text}
                </span>
              </div>
              <div className="question-row-meta">
                {q.flag_note && <span className="flag-note">{q.flag_note}</span>}
              </div>
            </div>
          ))}
        </section>
      )}

      <SourcePanel projectId={typed.id} isAdmin={isAdmin} />

      {isAdmin && members.length > 0 && (
        <section className="panel">
          <div className="panel-head">
            <h2>Team</h2>
          </div>
          {members.map((m) => (
            <div className="project-row" key={m.user_id}>
              <div className="project-title">
                {nameById.get(m.user_id) || "Someone"}
              </div>
              <span className="badge">{m.role}</span>
            </div>
          ))}
        </section>
      )}

      {isAdmin && assignments.length > 0 && (
        <section className="panel">
          <div className="panel-head"><h2>Review assignments</h2></div>
          {assignments.map((assignment) => {
            const scoped = questions.filter((q) => inScope(q, assignment));
            const revoked = assignment.revoked_at !== null;
            const rangeLabel = assignment.start_order_index === null
              ? "Whole paper"
              : `Questions ${assignment.start_order_index + 1}\u2013${(assignment.end_order_index ?? assignment.start_order_index) + 1}`;
            const statusLabel = revoked ? "Revoked" : assignment.status === "in_progress"
              ? "In progress"
              : assignment.status === "completed"
                ? "Completed"
                : "Assigned";
            return (
              <div className="assignment-row" key={assignment.id}>
                <div className="assignment-info">
                  <div className="project-title">{nameById.get(assignment.reviewer_id) || "Reviewer"}</div>
                  <div className="project-meta">{rangeLabel}</div>
                  <div className="assignment-progress">
                    {scoped.filter((q) => q.status === "verified").length} / {scoped.length} verified
                  </div>
                </div>
                <div className="assignment-actions">
                  <span className={`badge badge--${revoked || assignment.status === "completed" ? "completed" : assignment.status === "in_progress" ? "active" : "assigned"}`}>
                    {statusLabel}
                  </span>
                  {!revoked && <RevokeButton assignmentId={assignment.id} />}
                </div>
              </div>
            );
          })}
        </section>
      )}

      {isAdmin && <InviteForm projectId={typed.id} reviewers={reviewerList} totalQuestions={totalQuestions} />}

      {isAdmin && hasQuestions && (
        <section className="panel">
          <div className="panel-head">
            <h2>Questions ({totalQuestions})</h2>
          </div>
          <div className="question-list">
            {questions.map((q) => {
              const statusIcon = q.status === "verified" ? "\u2713" : q.status === "flagged" ? "\u26A0" : "\u25CB";
              const statusName = q.status === "verified" ? "checked" : q.status === "flagged" ? "flagged" : "not checked";
              const statusClass = q.status === "verified" ? "ql-verified" : q.status === "flagged" ? "ql-flagged" : "ql-unverified";
              return (
                <div className={`question-list-item ${statusClass}`} key={q.id}>
                  <Link className="question-list-link" href={`/projects/${id}/review?q=${q.order_index + 1}`}>
                    <span className="question-list-num">Q{q.order_index + 1}</span>
                    <span className="question-list-status" aria-hidden="true">{statusIcon}</span>
                    <span className="visually-hidden">{statusName}</span>
                    <span className="question-list-text">
                      {q.question_text.length > 60 ? q.question_text.slice(0, 60) + "..." : q.question_text}
                    </span>
                  </Link>
                </div>
              );
            })}
          </div>
        </section>
      )}
    </main>
  );
}
