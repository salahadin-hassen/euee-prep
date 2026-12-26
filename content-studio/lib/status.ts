const STATUS_LABELS: Record<string, string> = {
  draft: "Draft",
  processing: "Processing",
  in_review: "In review",
  blocked: "Blocked",
  ready_for_approval: "Ready to approve",
  approved: "Approved",
  exported: "Exported",
  archived: "Archived",
};

export function friendlyStatus(status: string): string {
  return STATUS_LABELS[status] ?? status;
}
