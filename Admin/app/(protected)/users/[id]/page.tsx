"use client";

import * as React from "react";
import Link from "next/link";
import { useParams } from "next/navigation";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { ArrowLeft, Save } from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { formatDateTime, formatEtb } from "@/lib/utilities/format";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input, Textarea } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { Badge, statusTone } from "@/components/ui/badge";
import { Skeleton } from "@/components/ui/skeleton";
import { ErrorState } from "@/components/ui/state-view";
import { useToast } from "@/components/ui/toast";
import type { MarketplaceUser } from "@/types/admin";

interface UserDetailResponse {
  user: MarketplaceUser;
  notes?: Array<{ id: string; note: string; author: string; createdAt: string }>;
  activities?: Array<{ id: string; action: string; createdAt: string }>;
}

export default function UserDetailPage() {
  const params = useParams<{ id: string }>();
  const { notify } = useToast();
  const queryClient = useQueryClient();

  const query = useQuery({
    queryKey: ["admin-user-detail", params.id],
    queryFn: () =>
      adminApiFetch<UserDetailResponse>(`/api/admin/users/${params.id}`),
  });

  const [fullName, setFullName] = React.useState("");
  const [phone, setPhone] = React.useState("");
  const [status, setStatus] = React.useState("active");
  const [adminNote, setAdminNote] = React.useState("");

  React.useEffect(() => {
    if (query.data?.user) {
      setFullName(query.data.user.fullName);
      setPhone(query.data.user.phone);
      setStatus(query.data.user.status);
    }
  }, [query.data]);

  const updateMutation = useMutation({
    mutationFn: () =>
      adminApiFetch(`/api/admin/users/${params.id}`, {
        method: "PATCH",
        body: JSON.stringify({ fullName, phone, status }),
      }),
    onSuccess: () => {
      notify({ title: "User profile saved", variant: "success" });
      queryClient.invalidateQueries({ queryKey: ["admin-user-detail", params.id] });
    },
    onError: (err) => {
      notify({
        title: "Update failed",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const noteMutation = useMutation({
    mutationFn: () =>
      adminApiFetch(`/api/admin/users/${params.id}/notes`, {
        method: "POST",
        body: JSON.stringify({ note: adminNote }),
      }),
    onSuccess: () => {
      setAdminNote("");
      notify({ title: "Administrative note added", variant: "success" });
      queryClient.invalidateQueries({ queryKey: ["admin-user-detail", params.id] });
    },
    onError: (err) => {
      notify({
        title: "Failed to save note",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  if (query.isLoading) return <Skeleton className="h-96 w-full" />;
  if (query.error) {
    const err = query.error as AdminApiError;
    return (
      <ErrorState
        message={err.message}
        endpointMissing={err.endpointMissing}
        onRetry={() => query.refetch()}
      />
    );
  }

  const u = query.data?.user;
  if (!u) return null;

  return (
    <div className="space-y-5">
      <Link
        href="/users"
        className="inline-flex items-center gap-1.5 text-xs font-semibold text-[#0E4B30] hover:underline"
      >
        <ArrowLeft className="h-3.5 w-3.5" />
        Back to Users
      </Link>

      <div className="grid grid-cols-1 gap-5 lg:grid-cols-3">
        <Card className="lg:col-span-2">
          <CardHeader>
            <div className="flex items-center justify-between">
              <CardTitle>{u.fullName}</CardTitle>
              <Badge tone={statusTone(u.status)}>{u.status}</Badge>
            </div>
          </CardHeader>
          <CardContent className="space-y-4">
            <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
              <div>
                <label className="mb-1 block text-xs font-semibold">Full Name</label>
                <Input value={fullName} onChange={(e) => setFullName(e.target.value)} />
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">Phone</label>
                <Input value={phone} onChange={(e) => setPhone(e.target.value)} />
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">Email (Read-Only)</label>
                <Input value={u.email} disabled />
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">Account Status</label>
                <Select value={status} onChange={(e) => setStatus(e.target.value)}>
                  <option value="active">Active</option>
                  <option value="suspended">Suspended</option>
                  <option value="pending">Pending Verification</option>
                </Select>
              </div>
            </div>
            <div className="flex justify-end">
              <Button
                onClick={() => updateMutation.mutate()}
                loading={updateMutation.isPending}
              >
                <Save className="h-4 w-4" />
                Save User Changes
              </Button>
            </div>
          </CardContent>
        </Card>

        <Card>
          <CardHeader>
            <CardTitle>Account Summary</CardTitle>
          </CardHeader>
          <CardContent className="space-y-3 text-sm">
            <div className="flex justify-between">
              <span className="text-[#737B75]">Wallet Balance</span>
              <span className="font-bold text-[#0E4B30]">{formatEtb(u.walletBalanceEtb)}</span>
            </div>
            <div className="flex justify-between">
              <span className="text-[#737B75]">Total Products</span>
              <span className="font-semibold">{u.totalProducts}</span>
            </div>
            <div className="flex justify-between">
              <span className="text-[#737B75]">Total Orders</span>
              <span className="font-semibold">{u.totalOrders}</span>
            </div>
            <div className="flex justify-between">
              <span className="text-[#737B75]">Joined</span>
              <span>{formatDateTime(u.createdAt)}</span>
            </div>
          </CardContent>
        </Card>

        <Card className="lg:col-span-2">
          <CardHeader>
            <CardTitle>Activity History</CardTitle>
          </CardHeader>
          <CardContent>
            {!query.data?.activities?.length ? (
              <p className="text-xs text-[#737B75]">No activity events recorded.</p>
            ) : (
              <div className="divide-y divide-[#E9ECE9]">
                {query.data.activities.map((a) => (
                  <div key={a.id} className="flex justify-between py-2.5 text-xs">
                    <span>{a.action}</span>
                    <span className="text-[#737B75]">{formatDateTime(a.createdAt)}</span>
                  </div>
                ))}
              </div>
            )}
          </CardContent>
        </Card>

        <Card>
          <CardHeader>
            <CardTitle>Administrative Notes</CardTitle>
          </CardHeader>
          <CardContent className="space-y-3">
            <Textarea
              value={adminNote}
              onChange={(e) => setAdminNote(e.target.value)}
              placeholder="Add internal audit/support note..."
            />
            <Button
              size="sm"
              className="w-full"
              disabled={!adminNote.trim()}
              loading={noteMutation.isPending}
              onClick={() => noteMutation.mutate()}
            >
              Add Note
            </Button>
            <div className="space-y-2 pt-2">
              {(query.data?.notes ?? []).map((n) => (
                <div
                  key={n.id}
                  className="rounded-xl border border-[#E9ECE9] bg-[#F8F9F7] p-2.5 text-xs"
                >
                  <p className="text-[#202820]">{n.note}</p>
                  <p className="mt-1 text-[10px] text-[#737B75]">
                    {n.author} · {formatDateTime(n.createdAt)}
                  </p>
                </div>
              ))}
            </div>
          </CardContent>
        </Card>
      </div>
    </div>
  );
}
