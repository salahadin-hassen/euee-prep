/**
 * The distribution gate (docs/content-pipeline.md, "Rights").
 *
 * Technical validity never makes a paper distributable. A paper may be
 * distributed only when its rights basis allows it, or when the owner has
 * recorded a documented legal exception for it. The pipeline never changes a
 * rights basis and never creates an exception. Today every paper in the
 * content repository is `public_exam_unverified`, so every paper is blocked
 * unless the owner records an exception.
 *
 * The database applies the same rule in paper_distribution_eligibility();
 * this copy is for release candidates built outside the studio.
 */

export const DISTRIBUTABLE_RIGHTS_BASES = ["own_work", "licensed", "permission_granted"] as const;

export interface RightsException {
  id: string;
  document_reference: string;
  revoked_at: string | null;
}

export interface Eligibility {
  eligible: boolean;
  rightsBasis: string | null;
  reason: string;
  exceptionId: string | null;
}

export function distributionEligibility(
  rightsBasis: string | null | undefined,
  exception: RightsException | null = null,
): Eligibility {
  const basis = rightsBasis ?? null;
  if (!basis) return { eligible: false, rightsBasis: null, reason: "No rights basis is recorded.", exceptionId: null };
  if ((DISTRIBUTABLE_RIGHTS_BASES as readonly string[]).includes(basis)) {
    return { eligible: true, rightsBasis: basis, reason: "Rights basis allows distribution.", exceptionId: null };
  }
  if (exception && !exception.revoked_at && exception.document_reference.trim().length >= 10) {
    return { eligible: true, rightsBasis: basis, reason: "Documented rights exception recorded by the owner.", exceptionId: exception.id };
  }
  return {
    eligible: false,
    rightsBasis: basis,
    reason: `Rights basis is ${basis} and no documented exception is recorded. Distribution is blocked.`,
    exceptionId: null,
  };
}
