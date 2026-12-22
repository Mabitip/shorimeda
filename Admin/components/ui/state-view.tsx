"use client";

import * as React from "react";
import { AlertCircle, RefreshCw, Inbox, ShieldAlert } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";

export function ErrorState({
  title = "Unable to load data",
  message,
  endpointMissing,
  onRetry,
}: {
  title?: string;
  message: string;
  endpointMissing?: boolean;
  onRetry?: () => void;
}) {
  return (
    <Card className="border-[#D64545]/25 bg-white">
      <CardContent className="flex flex-col items-center justify-center py-10 text-center">
        <div className="mb-3 flex h-12 w-12 items-center justify-center rounded-full bg-[#D64545]/10 text-[#D64545]">
          {endpointMissing ? (
            <ShieldAlert className="h-6 w-6" />
          ) : (
            <AlertCircle className="h-6 w-6" />
          )}
        </div>
        <h3 className="text-base font-semibold text-[#202820]">{title}</h3>
        <p className="mt-1 max-w-md text-sm text-[#737B75]">{message}</p>
        {endpointMissing ? (
          <p className="mt-2 rounded-lg border border-[#D99B26]/30 bg-[#D99B26]/10 px-3 py-1.5 text-xs text-[#8F610C]">
            This admin endpoint is documented in Admin/ADMIN_API_CONTRACT.md for
            backend implementation.
          </p>
        ) : null}
        {onRetry ? (
          <Button
            variant="outline"
            size="sm"
            className="mt-4"
            onClick={onRetry}
          >
            <RefreshCw className="h-3.5 w-3.5" />
            Retry
          </Button>
        ) : null}
      </CardContent>
    </Card>
  );
}

export function EmptyState({
  title = "No records found",
  description = "No items match your current filter or search criteria.",
  action,
}: {
  title?: string;
  description?: string;
  action?: React.ReactNode;
}) {
  return (
    <div className="flex flex-col items-center justify-center rounded-2xl border border-dashed border-[#E5E9E5] bg-white px-6 py-12 text-center">
      <div className="mb-3 flex h-11 w-11 items-center justify-center rounded-full bg-[#F8F9F7] text-[#737B75]">
        <Inbox className="h-5 w-5" />
      </div>
      <p className="text-sm font-semibold text-[#202820]">{title}</p>
      <p className="mt-1 max-w-sm text-xs text-[#737B75]">{description}</p>
      {action ? <div className="mt-4">{action}</div> : null}
    </div>
  );
}
