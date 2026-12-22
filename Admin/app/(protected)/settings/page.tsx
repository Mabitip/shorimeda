"use client";

import * as React from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Save } from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Select } from "@/components/ui/select";
import { Switch } from "@/components/ui/switch";
import { Skeleton } from "@/components/ui/skeleton";
import { ErrorState } from "@/components/ui/state-view";
import { useToast } from "@/components/ui/toast";
import type { SystemSettingsData } from "@/types/admin";

export default function SystemSettingsPage() {
  const { notify } = useToast();
  const queryClient = useQueryClient();

  const query = useQuery({
    queryKey: ["admin-settings"],
    queryFn: () => adminApiFetch<SystemSettingsData>("/api/admin/settings"),
  });

  const [formState, setFormState] = React.useState<SystemSettingsData | null>(
    null
  );

  React.useEffect(() => {
    if (query.data) {
      setFormState(query.data);
    }
  }, [query.data]);

  const saveMutation = useMutation({
    mutationFn: (payload: SystemSettingsData) =>
      adminApiFetch("/api/admin/settings", {
        method: "PUT",
        body: JSON.stringify(payload),
      }),
    onSuccess: () => {
      notify({
        title: "System settings saved",
        description: "Updated policies are active across Shiromeda.",
        variant: "success",
      });
      queryClient.invalidateQueries({ queryKey: ["admin-settings"] });
    },
    onError: (err) => {
      notify({
        title: "Failed to save settings",
        description: err instanceof AdminApiError ? err.message : "Error",
        variant: "error",
      });
    },
  });

  const apiErr = query.error as AdminApiError | null;

  return (
    <div className="space-y-5">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h2 className="text-lg font-semibold text-[#202820]">
            Global System &amp; Marketplace Settings
          </h2>
          <p className="text-xs text-[#737B75]">
            Configure brand metadata, approval enforcement, posting limits, currency, localization, and security policies.
          </p>
        </div>
        {formState ? (
          <Button
            onClick={() => saveMutation.mutate(formState)}
            loading={saveMutation.isPending}
          >
            <Save className="h-4 w-4" />
            Save Settings
          </Button>
        ) : null}
      </div>

      {apiErr ? (
        <ErrorState
          message={apiErr.message}
          endpointMissing={apiErr.endpointMissing}
          onRetry={() => query.refetch()}
        />
      ) : query.isLoading || !formState ? (
        <Skeleton className="h-96 w-full" />
      ) : (
        <div className="grid grid-cols-1 gap-5 lg:grid-cols-2">
          <Card>
            <CardHeader>
              <CardTitle>Brand &amp; Support Settings</CardTitle>
            </CardHeader>
            <CardContent className="space-y-3">
              <div>
                <label className="mb-1 block text-xs font-semibold">Application Name</label>
                <Input
                  value={formState.brand.appName}
                  onChange={(e) =>
                    setFormState({
                      ...formState,
                      brand: { ...formState.brand, appName: e.target.value },
                    })
                  }
                />
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">Support Email</label>
                <Input
                  value={formState.brand.supportEmail}
                  onChange={(e) =>
                    setFormState({
                      ...formState,
                      brand: { ...formState.brand, supportEmail: e.target.value },
                    })
                  }
                />
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">Support Phone</label>
                <Input
                  value={formState.brand.supportPhone}
                  onChange={(e) =>
                    setFormState({
                      ...formState,
                      brand: { ...formState.brand, supportPhone: e.target.value },
                    })
                  }
                />
              </div>
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle>Marketplace Rules</CardTitle>
            </CardHeader>
            <CardContent className="space-y-3">
              <div className="flex items-center justify-between rounded-xl border border-[#E9ECE9] p-3">
                <div>
                  <p className="text-xs font-semibold">Require Product Approval</p>
                  <p className="text-[11px] text-[#737B75]">
                    New listings wait in Pending Approval before public visibility
                  </p>
                </div>
                <Switch
                  checked={formState.marketplace.requireProductApproval}
                  onCheckedChange={(v) =>
                    setFormState({
                      ...formState,
                      marketplace: {
                        ...formState.marketplace,
                        requireProductApproval: v,
                      },
                    })
                  }
                />
              </div>
              <div className="grid grid-cols-3 gap-2">
                <div>
                  <label className="mb-1 block text-xs font-semibold">Free Posts / Day</label>
                  <Input
                    type="number"
                    value={formState.marketplace.dailyFreePostLimit}
                    onChange={(e) =>
                      setFormState({
                        ...formState,
                        marketplace: {
                          ...formState.marketplace,
                          dailyFreePostLimit: Number(e.target.value),
                        },
                      })
                    }
                  />
                </div>
                <div>
                  <label className="mb-1 block text-xs font-semibold">Posting Fee (ETB)</label>
                  <Input
                    type="number"
                    value={formState.marketplace.paidPostFeeEtb}
                    onChange={(e) =>
                      setFormState({
                        ...formState,
                        marketplace: {
                          ...formState.marketplace,
                          paidPostFeeEtb: Number(e.target.value),
                        },
                      })
                    }
                  />
                </div>
                <div>
                  <label className="mb-1 block text-xs font-semibold">Expiry (Days)</label>
                  <Input
                    type="number"
                    value={formState.marketplace.productExpirationDays}
                    onChange={(e) =>
                      setFormState({
                        ...formState,
                        marketplace: {
                          ...formState.marketplace,
                          productExpirationDays: Number(e.target.value),
                        },
                      })
                    }
                  />
                </div>
              </div>
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle>Financial &amp; Application Settings</CardTitle>
            </CardHeader>
            <CardContent className="space-y-3">
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="mb-1 block text-xs font-semibold">Currency</label>
                  <Input
                    value={formState.financial.currency}
                    onChange={(e) =>
                      setFormState({
                        ...formState,
                        financial: { ...formState.financial, currency: e.target.value },
                      })
                    }
                  />
                </div>
                <div>
                  <label className="mb-1 block text-xs font-semibold">Default Language</label>
                  <Select
                    value={formState.application.defaultLanguage}
                    onChange={(e) =>
                      setFormState({
                        ...formState,
                        application: {
                          ...formState.application,
                          defaultLanguage: e.target.value as "en" | "am" | "om" | "ti",
                        },
                      })
                    }
                  >
                    <option value="en">English</option>
                    <option value="am">Amharic (አማርኛ)</option>
                    <option value="om">Afaan Oromo</option>
                    <option value="ti">Tigrinya</option>
                  </Select>
                </div>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="mb-1 block text-xs font-semibold">Min Top-Up (ETB)</label>
                  <Input
                    type="number"
                    value={formState.financial.minTopUpEtb}
                    onChange={(e) =>
                      setFormState({
                        ...formState,
                        financial: {
                          ...formState.financial,
                          minTopUpEtb: Number(e.target.value),
                        },
                      })
                    }
                  />
                </div>
                <div>
                  <label className="mb-1 block text-xs font-semibold">Max Top-Up (ETB)</label>
                  <Input
                    type="number"
                    value={formState.financial.maxTopUpEtb}
                    onChange={(e) =>
                      setFormState({
                        ...formState,
                        financial: {
                          ...formState.financial,
                          maxTopUpEtb: Number(e.target.value),
                        },
                      })
                    }
                  />
                </div>
              </div>
              <div className="flex items-center justify-between rounded-xl border border-[#D99B26]/30 bg-[#D99B26]/8 p-3">
                <div>
                  <p className="text-xs font-semibold">Maintenance Mode</p>
                  <p className="text-[11px] text-[#737B75]">
                    Temporarily pause customer &amp; seller mutations during backend upgrades
                  </p>
                </div>
                <Switch
                  checked={formState.application.maintenanceMode}
                  onCheckedChange={(v) =>
                    setFormState({
                      ...formState,
                      application: { ...formState.application, maintenanceMode: v },
                    })
                  }
                />
              </div>
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <CardTitle>Security Policies</CardTitle>
            </CardHeader>
            <CardContent className="space-y-3">
              <div>
                <label className="mb-1 block text-xs font-semibold">
                  Admin Session Timeout (Minutes)
                </label>
                <Input
                  type="number"
                  value={formState.security.sessionTimeoutMinutes}
                  onChange={(e) =>
                    setFormState({
                      ...formState,
                      security: {
                        ...formState.security,
                        sessionTimeoutMinutes: Number(e.target.value),
                      },
                    })
                  }
                />
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold">
                  Max Failed Login Attempts Before Lockout
                </label>
                <Input
                  type="number"
                  value={formState.security.maxLoginAttempts}
                  onChange={(e) =>
                    setFormState({
                      ...formState,
                      security: {
                        ...formState.security,
                        maxLoginAttempts: Number(e.target.value),
                      },
                    })
                  }
                />
              </div>
            </CardContent>
          </Card>
        </div>
      )}
    </div>
  );
}
