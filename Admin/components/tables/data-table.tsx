"use client";

import * as React from "react";
import {
  ArrowDownUp,
  ChevronLeft,
  ChevronRight,
  Columns3,
  Download,
  Search,
} from "lucide-react";
import { Input } from "@/components/ui/input";
import { Button } from "@/components/ui/button";
import { Skeleton } from "@/components/ui/skeleton";
import { EmptyState, ErrorState } from "@/components/ui/state-view";
import { cn, downloadCsv } from "@/lib/utilities/format";

export interface DataColumn<T> {
  key: string;
  header: string;
  sortable?: boolean;
  defaultHidden?: boolean;
  className?: string;
  render: (row: T) => React.ReactNode;
  exportValue?: (row: T) => string | number | boolean | null | undefined;
}

interface DataTableProps<T extends { id: string }> {
  columns: DataColumn<T>[];
  rows: T[];
  total: number;
  page: number;
  limit: number;
  onPageChange: (page: number) => void;
  search?: string;
  onSearchChange?: (val: string) => void;
  searchPlaceholder?: string;
  sortBy?: string;
  sortOrder?: "asc" | "desc";
  onSortChange?: (key: string) => void;
  loading?: boolean;
  error?: { message: string; endpointMissing?: boolean } | null;
  onRetry?: () => void;
  exportFilename?: string;
  toolbarExtra?: React.ReactNode;
  selectable?: boolean;
  selectedIds?: string[];
  onSelectedIdsChange?: (ids: string[]) => void;
  bulkActions?: React.ReactNode;
  emptyTitle?: string;
  emptyDescription?: string;
}

export function DataTable<T extends { id: string }>({
  columns,
  rows,
  total,
  page,
  limit,
  onPageChange,
  search,
  onSearchChange,
  searchPlaceholder = "Search...",
  sortBy,
  sortOrder,
  onSortChange,
  loading,
  error,
  onRetry,
  exportFilename,
  toolbarExtra,
  selectable,
  selectedIds = [],
  onSelectedIdsChange,
  bulkActions,
  emptyTitle,
  emptyDescription,
}: DataTableProps<T>) {
  const [hiddenCols, setHiddenCols] = React.useState<Record<string, boolean>>(() => {
    const initial: Record<string, boolean> = {};
    columns.forEach((c) => {
      if (c.defaultHidden) initial[c.key] = true;
    });
    return initial;
  });
  const [colMenuOpen, setColMenuOpen] = React.useState(false);

  const visibleColumns = columns.filter((c) => !hiddenCols[c.key]);
  const totalPages = Math.max(1, Math.ceil(total / limit));
  const allSelected =
    rows.length > 0 && rows.every((r) => selectedIds.includes(r.id));

  const toggleAll = () => {
    if (!onSelectedIdsChange) return;
    if (allSelected) {
      onSelectedIdsChange([]);
    } else {
      onSelectedIdsChange(rows.map((r) => r.id));
    }
  };

  const toggleRow = (id: string) => {
    if (!onSelectedIdsChange) return;
    if (selectedIds.includes(id)) {
      onSelectedIdsChange(selectedIds.filter((item) => item !== id));
    } else {
      onSelectedIdsChange([...selectedIds, id]);
    }
  };

  const handleExport = () => {
    if (!exportFilename) return;
    const exportRows = rows.map((row) => {
      const obj: Record<string, unknown> = {};
      visibleColumns.forEach((col) => {
        if (col.exportValue) {
          obj[col.header] = col.exportValue(row) ?? "";
        }
      });
      return obj;
    });
    downloadCsv(exportFilename, exportRows);
  };

  return (
    <div className="space-y-3">
      <div className="flex flex-col gap-3 rounded-2xl border border-[#E5E9E5] bg-white p-4 sm:flex-row sm:items-center sm:justify-between">
        <div className="flex flex-1 flex-wrap items-center gap-2.5">
          {onSearchChange ? (
            <div className="relative w-full sm:max-w-xs">
              <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-[#737B75]" />
              <Input
                value={search ?? ""}
                onChange={(e) => onSearchChange(e.target.value)}
                placeholder={searchPlaceholder}
                className="pl-9"
              />
            </div>
          ) : null}
          {toolbarExtra}
        </div>

        <div className="flex flex-wrap items-center gap-2">
          {selectedIds.length > 0 && bulkActions ? (
            <div className="flex items-center gap-2 rounded-xl border border-[#0E4B30]/20 bg-[#0E4B30]/5 px-3 py-1.5 text-xs font-medium text-[#0E4B30]">
              <span>{selectedIds.length} selected</span>
              {bulkActions}
            </div>
          ) : null}

          <div className="relative">
            <Button
              variant="secondary"
              size="sm"
              onClick={() => setColMenuOpen((o) => !o)}
            >
              <Columns3 className="h-3.5 w-3.5" />
              Columns
            </Button>
            {colMenuOpen ? (
              <div className="absolute right-0 z-30 mt-2 w-48 rounded-xl border border-[#E5E9E5] bg-white p-2 shadow-lg">
                {columns.map((col) => (
                  <label
                    key={col.key}
                    className="flex cursor-pointer items-center gap-2 rounded-lg px-2 py-1.5 text-xs text-[#202820] hover:bg-[#F8F9F7]"
                  >
                    <input
                      type="checkbox"
                      checked={!hiddenCols[col.key]}
                      onChange={() =>
                        setHiddenCols((prev) => ({
                          ...prev,
                          [col.key]: !prev[col.key],
                        }))
                      }
                      className="accent-[#0E4B30]"
                    />
                    <span>{col.header}</span>
                  </label>
                ))}
              </div>
            ) : null}
          </div>

          {exportFilename ? (
            <Button
              variant="secondary"
              size="sm"
              onClick={handleExport}
              disabled={rows.length === 0}
            >
              <Download className="h-3.5 w-3.5" />
              Export CSV
            </Button>
          ) : null}
        </div>
      </div>

      {error ? (
        <ErrorState
          message={error.message}
          endpointMissing={error.endpointMissing}
          onRetry={onRetry}
        />
      ) : loading ? (
        <div className="space-y-2 rounded-2xl border border-[#E5E9E5] bg-white p-4">
          {Array.from({ length: 6 }).map((_, idx) => (
            <Skeleton key={idx} className="h-11 w-full" />
          ))}
        </div>
      ) : rows.length === 0 ? (
        <EmptyState title={emptyTitle} description={emptyDescription} />
      ) : (
        <div className="overflow-hidden rounded-2xl border border-[#E5E9E5] bg-white">
          <div className="overflow-x-auto">
            <table className="w-full border-collapse text-left text-sm">
              <thead>
                <tr className="border-b border-[#E9ECE9] bg-[#F8F9F7]">
                  {selectable ? (
                    <th className="w-10 px-4 py-3">
                      <input
                        type="checkbox"
                        checked={allSelected}
                        onChange={toggleAll}
                        aria-label="Select all rows"
                        className="accent-[#0E4B30]"
                      />
                    </th>
                  ) : null}
                  {visibleColumns.map((col) => (
                    <th
                      key={col.key}
                      className={cn(
                        "px-4 py-3 text-xs font-semibold uppercase tracking-wide text-[#737B75] whitespace-nowrap",
                        col.className
                      )}
                    >
                      {col.sortable && onSortChange ? (
                        <button
                          type="button"
                          onClick={() => onSortChange(col.key)}
                          className="inline-flex items-center gap-1 hover:text-[#202820] cursor-pointer"
                        >
                          <span>{col.header}</span>
                          <ArrowDownUp
                            className={cn(
                              "h-3 w-3",
                              sortBy === col.key
                                ? "text-[#0E4B30]"
                                : "text-[#A6ACA7]"
                            )}
                          />
                          {sortBy === col.key ? (
                            <span className="text-[10px] text-[#0E4B30]">
                              {sortOrder === "asc" ? "↑" : "↓"}
                            </span>
                          ) : null}
                        </button>
                      ) : (
                        col.header
                      )}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody className="divide-y divide-[#E9ECE9]">
                {rows.map((row) => (
                  <tr
                    key={row.id}
                    className="transition-colors hover:bg-[#F8F9F7]/70"
                  >
                    {selectable ? (
                      <td className="px-4 py-3">
                        <input
                          type="checkbox"
                          checked={selectedIds.includes(row.id)}
                          onChange={() => toggleRow(row.id)}
                          aria-label={`Select row ${row.id}`}
                          className="accent-[#0E4B30]"
                        />
                      </td>
                    ) : null}
                    {visibleColumns.map((col) => (
                      <td
                        key={col.key}
                        className={cn(
                          "px-4 py-3 align-middle text-sm text-[#202820]",
                          col.className
                        )}
                      >
                        {col.render(row)}
                      </td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>

          <div className="flex flex-col items-center justify-between gap-3 border-t border-[#E9ECE9] px-4 py-3 text-xs text-[#737B75] sm:flex-row">
            <span>
              Showing page <strong className="text-[#202820]">{page}</strong> of{" "}
              <strong className="text-[#202820]">{totalPages}</strong> ({total}{" "}
              records)
            </span>
            <div className="flex items-center gap-2">
              <Button
                variant="secondary"
                size="sm"
                onClick={() => onPageChange(Math.max(1, page - 1))}
                disabled={page <= 1}
              >
                <ChevronLeft className="h-3.5 w-3.5" />
                Previous
              </Button>
              <Button
                variant="secondary"
                size="sm"
                onClick={() => onPageChange(Math.min(totalPages, page + 1))}
                disabled={page >= totalPages}
              >
                Next
                <ChevronRight className="h-3.5 w-3.5" />
              </Button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
