import { redirect, notFound } from "next/navigation";
import Link from "next/link";
import { createClient } from "@/lib/supabase/server";
import { isAdminRole, type AppRole } from "@/lib/auth/roles";
import { must } from "@/lib/supabase/must";
import { UUID, inScope, nextQuestion, questionNumber } from "@/lib/review-queue";
import { EditForm } from "./edit-form";
import { FlagForm } from "./flag-form";
import { ReopenForm, ReviewForm } from "./review-form";

export const dynamic = "force-dynamic";

interface Question {
  id: string;
  order_index: number;
  question_text: string;
  choices: string[];
  correct_answer: string;
  explanation: string;
  explanation_draft: string | null;
  status: string;
  flag_note: string | null;
  image_path: string | null;
  source_document_id: string | null;
  source_pdf_page: number | null;
  source_hashes: { figure?: string | null } | null;
  source_figure_declined: boolean;
  ai_predicted_choice_index: number | null;
  ai_confidence: string | null;
  ai_reasoning: string | null;
  ai_answer_basis: string | null;
  updated_at: string;
}

interface Assignment {
  id: string;
  start_order_index: number | null;
  end_order_index: number | null;
}

const letter = (index: number) => String.fromCharCode(65 + index);

export default async function ReviewPage({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>;
  searchParams: Promise<{ q?: string; after?: string; assignment?: string }>;
}) {
  const { id } = await params;
  const { q, after, assignment: assignmentParam } = await searchParams;
  if (!UUID.test(id)) notFound();
  const assignmentId = assignmentParam && UUID.test(assignmentParam) ? assignmentParam : null;

  const supabase = await createClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) redirect("/login");

  const profile = must(await supabase.from("profiles").select("role").eq("id", user.id).maybeSingle());
  const role = profile?.role as AppRole | undefined;
  if (!role || (!isAdminRole(role) && role !== "reviewer")) redirect("/projects");
  const admin = isAdminRole(role);

  const project = must(await supabase.from("projects").select("id, title, status").eq("id", id).maybeSingle());
  if (!project) notFound();

  let assignment: Assignment | null = null;
  if (!admin) {
    const open = supabase
      .from("review_assignments")
      .select("id, start_order_index, end_order_index")
      .eq("project_id", id)
      .eq("reviewer_id", user.id)
      .is("revoked_at", null);
    assignment = must(assignmentId
      ? await open.eq("id", assignmentId).maybeSingle()
      : await open.order("status").order("assigned_at", { ascending: true }).limit(1).maybeSingle()) as Assignment | null;
    if (!assignment) redirect("/projects");
  } else if (assignmentId) {
    assignment = must(await supabase
      .from("review_assignments")
      .select("id, start_order_index, end_order_index")
      .eq("id", assignmentId)
      .eq("project_id", id)
      .maybeSingle()) as Assignment | null;
  }

  const questions = ((must(await supabase
    .from("questions")
    .select("*")
    .eq("project_id", id)
    .order("order_index", { ascending: true })) ?? []) as Question[]).filter((question) => inScope(question, assignment));
  const pending = questions.filter((question) => question.status !== "verified");
  const verifiedCount = questions.length - pending.length;

  // ?q= opens exactly that question, checked or not; otherwise the next one to do.
  const requested = questionNumber(q);
  const current = (requested === null ? null : questions.find((question) => question.order_index === requested) ?? null)
    ?? nextQuestion(questions, questionNumber(after));

  const assignmentQuery = assignment ? `&assignment=${assignment.id}` : "";
  const reviewHref = (question: Question) => `/projects/${id}/review?q=${question.order_index + 1}${assignmentQuery}`;
  const links = (
    <div className="review-actions">
      {!admin && <Link className="button" href="/projects">My work</Link>}
      <Link className="button" href={`/projects/${id}`}>Back to paper</Link>
    </div>
  );

  if (!current) {
    return (
      <main className="content">
        <section className="hero">
          <div>
            <p className="eyebrow">{project.title}</p>
            <h1>{questions.length === 0 ? "No questions here" : "Review complete"}</h1>
            <p className="lede">
              {questions.length === 0
                ? "This paper has no questions in your part yet."
                : `All ${questions.length} questions are checked.`}
            </p>
          </div>
          {links}
        </section>
      </main>
    );
  }

  const position = pending.findIndex((question) => question.id === current.id);
  const previous = position > 0 ? pending[position - 1] : null;
  const next = position >= 0 && position < pending.length - 1 ? pending[position + 1] : null;

  const [imageUrl, source] = await Promise.all([
    current.image_path
      ? supabase.storage.from("question-images").createSignedUrl(current.image_path, 3600).then(({ data }) => data?.signedUrl ?? null)
      : null,
    current.source_document_id ? sourcePdf(supabase, current.source_document_id) : null,
  ]);
  const pictureMissing = Boolean(current.source_hashes?.figure) && !current.image_path && !current.source_figure_declined;
  const checked = current.status === "verified";
  const closed = project.status === "approved" || project.status === "exported" || project.status === "archived";
  const target = { questionId: current.id, projectId: id, orderIndex: current.order_index, assignmentId: assignment?.id ?? null };
  const suggested = current.ai_predicted_choice_index;
  const range = !assignment ? null
    : assignment.start_order_index === null ? "Whole paper"
      : `Questions ${assignment.start_order_index + 1}–${(assignment.end_order_index ?? assignment.start_order_index) + 1}`;

  return (
    <main className="content">
      <section className="hero">
        <div>
          <p className="eyebrow">{project.title}</p>
          <h1>Question {current.order_index + 1}</h1>
          <p className="lede">
            {verifiedCount} of {questions.length} checked, {pending.length} left{range ? ` (${range})` : ""}
          </p>
        </div>
        {links}
      </section>

      <div className="btn-stack" style={{ marginBottom: 16 }}>
        {previous && <Link className="button button-sm" href={reviewHref(previous)}>← Previous</Link>}
        {next && <Link className="button button-sm" href={reviewHref(next)}>Next →</Link>}
      </div>

      {/* Keyed by question: nothing typed for one question can be saved into another. */}
      <section className="panel" key={current.id}>
        {source && (
          <p className="project-meta" style={{ marginTop: 0 }}>
            {source.filename}{current.source_pdf_page ? `, page ${current.source_pdf_page}` : ""}{" "}
            {source.url && <a className="text-button" href={`${source.url}${current.source_pdf_page ? `#page=${current.source_pdf_page}` : ""}`} target="_blank" rel="noreferrer">Open PDF</a>}
          </p>
        )}
        {current.flag_note && <p className="notice-amber"><strong>Flagged:</strong> {current.flag_note}</p>}
        {current.image_path && !imageUrl && <p className="error" role="alert">The picture could not be loaded. Reload the page before checking this question.</p>}
        {imageUrl && (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={imageUrl} alt="Question picture" style={{ maxWidth: "100%", maxHeight: 420, marginBottom: 16, borderRadius: 8 }} />
        )}
        <h2 style={{ fontSize: 20, lineHeight: 1.5, marginBottom: 16, whiteSpace: "pre-wrap" }}>{current.question_text}</h2>
        <ul style={{ listStyle: "none", padding: 0, display: "grid", gap: 8 }}>
          {current.choices.map((choice, index) => {
            const right = checked && choice === current.correct_answer;
            return (
              <li key={index} style={{ padding: "10px 14px", border: `1px solid var(${right ? "--teal" : "--line"})`, borderRadius: 8, background: right ? "#e8f5f0" : undefined }}>
                {letter(index)}. {choice || <em>empty</em>}{right && <strong> (correct answer)</strong>}
              </li>
            );
          })}
        </ul>

        {checked ? (
          <>
            <h3>Explanation</h3>
            <p style={{ whiteSpace: "pre-wrap", lineHeight: 1.6 }}>{current.explanation || "None. Students see no explanation."}</p>
            {admin && project.status !== "archived" && <ReopenForm target={target} />}
            {!admin && <p className="project-meta">This question is checked. Ask an admin to reopen it if something is wrong.</p>}
          </>
        ) : closed ? (
          <p className="project-meta">This paper is closed. Nothing can be changed here.</p>
        ) : (
          <>
            <div style={{ marginTop: 20, padding: 14, border: "1px solid var(--line)", borderRadius: 8 }}>
              <strong>Suggested answer: {suggested === null || !current.choices[suggested] ? "none" : letter(suggested)}</strong>
              <p className="project-meta" style={{ marginBottom: 0 }}>
                Not checked by a person.{current.ai_confidence ? ` Confidence: ${current.ai_confidence}.` : ""}{current.ai_answer_basis ? ` ${current.ai_answer_basis}.` : ""}
              </p>
              {current.ai_reasoning && <p style={{ fontSize: 14, marginBottom: 0 }}>{current.ai_reasoning}</p>}
            </div>

            <EditForm
              questionId={current.id}
              projectId={id}
              updatedAt={current.updated_at}
              questionText={current.question_text}
              choices={current.choices}
              imageUrl={imageUrl}
              pictureMissing={pictureMissing}
            />
            <ReviewForm target={target} choices={current.choices} explanation={current.explanation || current.explanation_draft || ""} />
            <FlagForm target={target} note={current.flag_note} />
          </>
        )}
      </section>
    </main>
  );
}

/** The scanned paper an older question came from, when it was uploaded as a PDF. */
async function sourcePdf(supabase: Awaited<ReturnType<typeof createClient>>, documentId: string) {
  const { data } = await supabase
    .from("source_documents")
    .select("storage_path, original_filename")
    .eq("id", documentId)
    .maybeSingle();
  if (!data) return null;
  const { data: signed } = await supabase.storage.from("source-pdfs").createSignedUrl(data.storage_path, 3600);
  return { filename: data.original_filename as string, url: signed?.signedUrl ?? null };
}
