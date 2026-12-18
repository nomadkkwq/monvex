"use client";

import { useInfiniteQuery, useMutation, useQueryClient } from "@tanstack/react-query";

import { useApp } from "@/components/providers";
import { EmptyState, ErrorState, PageHeader, SkeletonRows } from "@/components/ui";
import { formatDateTime } from "@/lib/format";

export default function NotificationsPage() {
  const { api, mode } = useApp();
  const queryClient = useQueryClient();
  const list = useInfiniteQuery({
    queryKey: ["notifications", mode],
    queryFn: ({ pageParam }) => api.notifications(pageParam),
    initialPageParam: null as string | null,
    getNextPageParam: (last) => last.next_cursor ?? null,
  });
  const refresh = async () => {
    await queryClient.invalidateQueries({ queryKey: ["notifications", mode] });
    await queryClient.invalidateQueries({ queryKey: ["unread", mode] });
  };
  const markRead = useMutation({ mutationFn: (id: string) => api.markRead(id), onSuccess: refresh });
  const markAll = useMutation({ mutationFn: api.markAllRead, onSuccess: refresh });
  const items = list.data?.pages.flatMap((p) => p.items) ?? [];

  return (
    <>
      <PageHeader
        title="Notifications"
        description="Security alerts, confirmed transactions and paid requests."
        actions={
          <button type="button" className="btn btn-secondary btn-sm" disabled={markAll.isPending || items.every((n) => n.read_at)} onClick={() => markAll.mutate()}>
            Mark all as read
          </button>
        }
      />
      <div className="card">
        {list.isLoading ? (
          <SkeletonRows rows={5} />
        ) : list.isError ? (
          <ErrorState error={list.error} onRetry={() => void list.refetch()} />
        ) : items.length === 0 ? (
          <EmptyState title="You are all caught up" />
        ) : (
          <ul className="list">
            {items.map((n) => (
              <li key={n.id} className="row" style={{ alignItems: "flex-start" }}>
                <div style={{ display: "grid", gap: 4 }}>
                  <p style={{ fontWeight: n.read_at ? 400 : 700 }}>
                    {!n.read_at ? <span className="visually-hidden">Unread: </span> : null}
                    {n.title}
                    {n.kind.startsWith("security.") ? <span className="badge badge-warning" style={{ marginLeft: 8 }}>Security</span> : null}
                  </p>
                  <p className="muted" style={{ fontSize: 14 }}>
                    {n.body}
                  </p>
                  <p className="muted" style={{ fontSize: 13 }}>
                    {formatDateTime(n.created_at)}
                  </p>
                </div>
                {!n.read_at ? (
                  <button type="button" className="btn btn-ghost btn-sm" onClick={() => markRead.mutate(n.id)}>
                    Mark read
                  </button>
                ) : null}
              </li>
            ))}
          </ul>
        )}
        {list.hasNextPage ? (
          <button type="button" className="btn btn-secondary btn-sm" onClick={() => void list.fetchNextPage()}>
            Load more
          </button>
        ) : null}
      </div>
    </>
  );
}
