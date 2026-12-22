export const APP_ROLES = ["owner", "admin", "reviewer", "uploader", "pending"] as const;

/**
 * Staff roles that may use the studio. "pending" is what a new sign-up gets
 * (migration 20261223000002): it has a login but no access until an owner or
 * admin gives it a real role. A user with no profile at all (a student
 * account) is not staff either.
 */
export const STAFF_ROLES = ["owner", "admin", "reviewer", "uploader"] as const;

export function isStaffRole(role: string | null | undefined): role is AppRole {
  return (STAFF_ROLES as readonly string[]).includes(role ?? "");
}

export type AppRole = (typeof APP_ROLES)[number];

export function isAdminRole(role: AppRole): boolean {
  return role === "owner" || role === "admin";
}

export function dashboardPath(role: AppRole): string {
  void role;
  return "/projects";
}

export function canAccessAdminSurface(role: AppRole): boolean {
  return isAdminRole(role);
}

export function canAccessReviewerSurface(role: AppRole): boolean {
  return role === "reviewer" || role === "uploader" || isAdminRole(role);
}
