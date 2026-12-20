/**
 * Subjects a paper can be created for, by stream. Titles must match the app's
 * `SubjectCatalog`: the published slug is derived from them, and the app only
 * looks up the slugs it knows.
 */
const SHARED = ["English", "Mathematics", "SAT (Aptitude)"];

export const SUBJECTS_BY_STREAM: Record<string, readonly string[]> = {
  natural_science: [...SHARED, "Physics", "Chemistry", "Biology"],
  social_science: [...SHARED, "Geography", "History", "Economics"],
};

export const ALL_SUBJECTS = [...new Set(Object.values(SUBJECTS_BY_STREAM).flat())];
