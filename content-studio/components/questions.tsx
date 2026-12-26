import type { PackQuestion } from "@/lib/paper-changes";

/** The app shows a shared reading passage apart from its question (question_card.dart). */
const MARKER = "\n\nQuestion: ";
export function splitPassage(prompt: string): [string | null, string] {
  const at = prompt.lastIndexOf(MARKER);
  return at < 0 ? [null, prompt] : [prompt.slice(0, at), prompt.slice(at + MARKER.length)];
}

export function Questions({ questions }: { questions: PackQuestion[] }) {
  return (
    <div className="reading">
      <ol className="questions">
        {questions.map((q, i) => {
          const [passage, ask] = splitPassage(q.prompt);
          const shown = i > 0 && splitPassage(questions[i - 1].prompt)[0] === passage;
          return (
            <li className="q" id={`q${q.number}`} key={q.id}>
              {passage && !shown && <p className="passage">{passage}</p>}
              <span className="n">{q.number}</span>
              <div className="body">
                <p className="ask">{ask}</p>
                {/* A data: address inside the paper itself: nothing for next/image to fetch or resize. */}
                {/* eslint-disable-next-line @next/next/no-img-element */}
                {q.image && <img src={q.image} alt={`Picture for question ${q.number}`} />}
                <ul className="choices">
                  {q.choices.map((c, n) => (
                    <li key={n} className={n === q.correct_choice_index ? "right" : undefined}>
                      <b>{"ABCDEFGH"[n]}</b><span>{c}{n === q.correct_choice_index && <span className="hide">, the answer</span>}</span>
                    </li>
                  ))}
                </ul>
                {q.explanation && <p className="why">{q.explanation}</p>}
              </div>
            </li>
          );
        })}
      </ol>
      <nav className="sheet-side" aria-label="Go to a question">
        <h2>Go to a question</h2>
        <div className="numbers">{questions.map((q) => <a key={q.id} href={`#q${q.number}`}>{q.number}</a>)}</div>
      </nav>
    </div>
  );
}
