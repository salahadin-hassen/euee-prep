"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import type { NotificationRow } from "@/app/(studio)/_actions/notification";
import { markNotificationsRead, markAllRead } from "@/app/(studio)/_actions/notification";

const KIND_LABELS: Record<string, string> = {
  review_assigned: "Review assigned",
  review_ready: "Review ready",
};

function timeAgo(dateStr: string): string {
  const diff = Date.now() - new Date(dateStr).getTime();
  const mins = Math.floor(diff / 60000);
  if (mins < 1) return "just now";
  if (mins < 60) return `${mins}m ago`;
  const hrs = Math.floor(mins / 60);
  if (hrs < 24) return `${hrs}h ago`;
  const days = Math.floor(hrs / 24);
  return `${days}d ago`;
}

async function succeeded(action: Promise<boolean>): Promise<boolean> {
  try {
    return await action;
  } catch {
    return false;
  }
}

export function NotificationBell({ initialNotifications, initialUnread }: {
  initialNotifications: NotificationRow[];
  initialUnread: number;
}) {
  const router = useRouter();
  const [open, setOpen] = useState(false);
  const [notifications, setNotifications] = useState(initialNotifications);
  const [error, setError] = useState<string | null>(null);
  const [unread, setUnread] = useState(initialUnread);
  const ref = useRef<HTMLDivElement>(null);

  useEffect(() => {
    function handleClickOutside(e: MouseEvent) {
      if (ref.current && !ref.current.contains(e.target as Node)) setOpen(false);
    }
    document.addEventListener("mousedown", handleClickOutside);
    return () => document.removeEventListener("mousedown", handleClickOutside);
  }, []);

  const toggle = useCallback(() => {
    setOpen((prev) => !prev);
  }, []);

  // The page reloads its data after each action; show what came back.
  const [loaded, setLoaded] = useState(initialNotifications);
  if (loaded !== initialNotifications) {
    setLoaded(initialNotifications);
    setNotifications(initialNotifications);
    setUnread(initialUnread);
  }

  const markRead = useCallback(async (ids: string[]) => {
    if (!(await succeeded(markNotificationsRead(ids)))) return;
    setNotifications((prev) => prev.map((n) => ids.includes(n.id) ? { ...n, read: true } : n));
    setUnread((prev) => Math.max(0, prev - ids.length));
  }, []);

  const markAll = useCallback(async () => {
    if (!(await succeeded(markAllRead()))) {
      setError("Not saved. Try again.");
      return;
    }
    setError(null);
    setNotifications((prev) => prev.map((n) => ({ ...n, read: true })));
    setUnread(0);
  }, []);

  function handleNotificationClick(n: NotificationRow) {
    if (!n.read) markRead([n.id]);
    setOpen(false);
    if (n.assignment_id || n.kind === "review_assigned" || n.kind === "review_ready") {
      router.push(`/projects/${n.project_id}/review${n.assignment_id ? `?assignment=${n.assignment_id}` : ""}`);
    } else {
      router.push(`/projects/${n.project_id}`);
    }
  }

  return (
    <div className="notification-bell" ref={ref}>
      <button
        className="bell-button"
        type="button"
        onClick={toggle}
        aria-expanded={open}
        aria-label={`Notifications${unread > 0 ? ` (${unread} unread)` : ""}`}
      >
        <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round">
          <path d="M18 8A6 6 0 0 0 6 8c0 7-3 9-3 9h18s-3-2-3-9" />
          <path d="M13.73 21a2 2 0 0 1-3.46 0" />
        </svg>
        {unread > 0 && <span className="bell-badge">{unread > 9 ? "9+" : unread}</span>}
      </button>

      {open && (
        <div className="notification-dropdown">
          <div className="dropdown-header">
            <span>Notifications</span>
            {unread > 0 && (
              <button className="text-button" type="button" onClick={markAll}>
                Mark all read
              </button>
            )}
          </div>
          {error && <p className="error" role="alert">{error}</p>}
          {notifications.length === 0 ? (
            <div className="dropdown-empty">No notifications yet.</div>
          ) : (
            <div className="dropdown-list">
              {notifications.map((n) => (
                <button
                  key={n.id}
                  className={`dropdown-item ${n.read ? "" : "unread"}`}
                  type="button"
                  onClick={() => handleNotificationClick(n)}
                >
                  <div className="item-title">{KIND_LABELS[n.kind] ?? "Paper update"}</div>
                  <div className="item-body">{n.title}{n.body ? `: ${n.body}` : ""}</div>
                  <div className="item-time">{timeAgo(n.created_at)}</div>
                </button>
              ))}
            </div>
          )}
        </div>
      )}
    </div>
  );
}
