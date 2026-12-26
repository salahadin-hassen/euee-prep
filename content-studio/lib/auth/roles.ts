/** The roles the database knows (profiles.role). Only owners and admins may use the studio. */
export const APP_ROLES = ["owner", "admin", "reviewer", "uploader", "pending"] as const;

export type AppRole = (typeof APP_ROLES)[number];

export function isAdminRole(role: AppRole): boolean {
  return role === "owner" || role === "admin";
}
