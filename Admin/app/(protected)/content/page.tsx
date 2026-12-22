"use client";

import * as React from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Plus, Save, Trash2 } from "lucide-react";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Input, Textarea } from "@/components/ui/input";
import { Skeleton } from "@/components/ui/skeleton";
import { ErrorState } from "@/components/ui/state-view";
import { useToast } from "@/components/ui/toast";
import type { ContentManagementData } from "@/types/admin";

export default function ContentPage() {
  const { notify } = useToast();
  const queryClient = useQueryClient();

  const query = useQuery({
    queryKey: ["admin-content"],
    queryFn: () => adminApiFetch<ContentManagementData>("/api/admin/content"),
  });

  const [aboutText, setAboutText] = React.useState("");
  const [privacyPolicy, setPrivacyPolicy] = React.useState("");
  const [terms, setTerms] = React.useState("");
  const [banners, setBanners] = React.useState<ContentManagementData["banners"]>([]);
  const [faqs, setFaqs] = React.useState<ContentManagementData["faqs"]>([]);

  React.useEffect(() => {
    if (query.data) {
      setAboutText(query.data.aboutText ?? "");
      setPrivacyPolicy(query.data.privacyPolicyText ?? "");
      setTerms(query.data.termsText ?? "");
      setBanners(query.data.banners ?? []);
      setFaqs(query.data.faqs ?? []);
    }
  }, [query.data]);

  const saveMutation = useMutation({
    mutationFn: () =>
      adminApiFetch("/api/admin/content", {
        method: "PUT",
        body: JSON.stringify({
          aboutText,
          privacyPolicyText: privacyPolicy,
          termsText: terms,
          banners,
          faqs,
        }),
      }),
    onSuccess: () => {
      notify({
        title: "Content published",
        description: "Flutter mobile clients receive updated content without app rebuilds.",
        variant: "success",
      });
      queryClient.invalidateQueries({ queryKey: ["admin-content"] });
    },
    onError: (err) => {
      notify({
        title: "Failed to save content",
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
            Dynamic Content &amp; Editorial Management
          </h2>
          <p className="text-xs text-[#737B75]">
            Update homepage banners, FAQs, About Shiromeda, Privacy Policy, and Terms served to mobile clients.
          </p>
        </div>
        <Button onClick={() => saveMutation.mutate()} loading={saveMutation.isPending}>
          <Save className="h-4 w-4" />
          Publish All Changes
        </Button>
      </div>

      {apiErr ? (
        <ErrorState
          message={apiErr.message}
          endpointMissing={apiErr.endpointMissing}
          onRetry={() => query.refetch()}
        />
      ) : query.isLoading ? (
        <Skeleton className="h-96 w-full" />
      ) : (
        <div className="space-y-5">
          <Card>
            <CardHeader>
              <div className="flex items-center justify-between">
                <CardTitle>Homepage Promotional Banners</CardTitle>
                <Button
                  size="sm"
                  variant="outline"
                  onClick={() =>
                    setBanners((prev) => [
                      ...prev,
                      {
                        id: `banner-${Date.now()}`,
                        title: "",
                        imageUrl: "",
                        occasion: "",
                        isActive: true,
                        sortOrder: prev.length,
                      },
                    ])
                  }
                >
                  <Plus className="h-3.5 w-3.5" />
                  Add Banner
                </Button>
              </div>
            </CardHeader>
            <CardContent className="space-y-3">
              {banners.length === 0 ? (
                <p className="text-xs text-[#737B75]">No banners configured yet.</p>
              ) : (
                banners.map((b, idx) => (
                  <div
                    key={b.id}
                    className="grid grid-cols-1 gap-2 rounded-xl border border-[#E9ECE9] p-3 sm:grid-cols-4"
                  >
                    <Input
                      value={b.title}
                      placeholder="Banner Title"
                      onChange={(e) => {
                        const copy = [...banners];
                        copy[idx] = { ...b, title: e.target.value };
                        setBanners(copy);
                      }}
                    />
                    <Input
                      value={b.imageUrl}
                      placeholder="Image URL"
                      onChange={(e) => {
                        const copy = [...banners];
                        copy[idx] = { ...b, imageUrl: e.target.value };
                        setBanners(copy);
                      }}
                    />
                    <Input
                      value={b.occasion ?? ""}
                      placeholder="Occasion / Campaign"
                      onChange={(e) => {
                        const copy = [...banners];
                        copy[idx] = { ...b, occasion: e.target.value };
                        setBanners(copy);
                      }}
                    />
                    <div className="flex items-center justify-end gap-2">
                      <Button
                        size="sm"
                        variant="secondary"
                        onClick={() =>
                          setBanners((prev) => prev.filter((_, i) => i !== idx))
                        }
                      >
                        <Trash2 className="h-3.5 w-3.5 text-[#D64545]" />
                      </Button>
                    </div>
                  </div>
                ))
              )}
            </CardContent>
          </Card>

          <Card>
            <CardHeader>
              <div className="flex items-center justify-between">
                <CardTitle>Frequently Asked Questions (FAQs)</CardTitle>
                <Button
                  size="sm"
                  variant="outline"
                  onClick={() =>
                    setFaqs((prev) => [
                      ...prev,
                      {
                        id: `faq-${Date.now()}`,
                        question: "",
                        answer: "",
                        category: "General",
                        sortOrder: prev.length,
                      },
                    ])
                  }
                >
                  <Plus className="h-3.5 w-3.5" />
                  Add FAQ
                </Button>
              </div>
            </CardHeader>
            <CardContent className="space-y-3">
              {faqs.map((faq, idx) => (
                <div
                  key={faq.id}
                  className="space-y-2 rounded-xl border border-[#E9ECE9] p-3"
                >
                  <div className="flex gap-2">
                    <Input
                      value={faq.question}
                      placeholder="Question"
                      onChange={(e) => {
                        const copy = [...faqs];
                        copy[idx] = { ...faq, question: e.target.value };
                        setFaqs(copy);
                      }}
                    />
                    <Input
                      className="w-40"
                      value={faq.category}
                      placeholder="Category"
                      onChange={(e) => {
                        const copy = [...faqs];
                        copy[idx] = { ...faq, category: e.target.value };
                        setFaqs(copy);
                      }}
                    />
                    <Button
                      size="sm"
                      variant="secondary"
                      onClick={() => setFaqs((prev) => prev.filter((_, i) => i !== idx))}
                    >
                      <Trash2 className="h-3.5 w-3.5 text-[#D64545]" />
                    </Button>
                  </div>
                  <Textarea
                    value={faq.answer}
                    placeholder="Answer..."
                    onChange={(e) => {
                      const copy = [...faqs];
                      copy[idx] = { ...faq, answer: e.target.value };
                      setFaqs(copy);
                    }}
                  />
                </div>
              ))}
            </CardContent>
          </Card>

          <div className="grid grid-cols-1 gap-5 lg:grid-cols-3">
            <Card>
              <CardHeader>
                <CardTitle>About Shiromeda</CardTitle>
              </CardHeader>
              <CardContent>
                <Textarea
                  className="min-h-[180px]"
                  value={aboutText}
                  onChange={(e) => setAboutText(e.target.value)}
                />
              </CardContent>
            </Card>
            <Card>
              <CardHeader>
                <CardTitle>Privacy Policy</CardTitle>
              </CardHeader>
              <CardContent>
                <Textarea
                  className="min-h-[180px]"
                  value={privacyPolicy}
                  onChange={(e) => setPrivacyPolicy(e.target.value)}
                />
              </CardContent>
            </Card>
            <Card>
              <CardHeader>
                <CardTitle>Terms &amp; Conditions</CardTitle>
              </CardHeader>
              <CardContent>
                <Textarea
                  className="min-h-[180px]"
                  value={terms}
                  onChange={(e) => setTerms(e.target.value)}
                />
              </CardContent>
            </Card>
          </div>
        </div>
      )}
    </div>
  );
}
