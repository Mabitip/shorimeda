"use client";

import * as React from "react";
import { useRouter } from "next/navigation";
import { useForm } from "react-hook-form";
import { zodResolver } from "@hookform/resolvers/zod";
import {
  Eye,
  EyeOff,
  Lock,
  Mail,
  ShieldCheck,
  ArrowLeft,
  CheckCircle2,
} from "lucide-react";
import {
  adminLoginSchema,
  forgotPasswordSchema,
  resetPasswordSchema,
  type AdminLoginInput,
  type ForgotPasswordInput,
  type ResetPasswordInput,
} from "@/lib/validation/schemas";
import { adminApiFetch, AdminApiError } from "@/lib/api/client";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Card, CardContent } from "@/components/ui/card";

type AuthMode = "login" | "forgot" | "reset" | "done";

export default function AdminLoginPage() {
  const router = useRouter();
  const [mode, setMode] = React.useState<AuthMode>("login");
  const [showPassword, setShowPassword] = React.useState(false);
  const [serverError, setServerError] = React.useState<string | null>(null);
  const [recoveryEmail, setRecoveryEmail] = React.useState("");

  const loginForm = useForm<AdminLoginInput>({
    resolver: zodResolver(adminLoginSchema),
    defaultValues: { email: "", password: "", rememberSession: true },
  });

  const forgotForm = useForm<ForgotPasswordInput>({
    resolver: zodResolver(forgotPasswordSchema),
    defaultValues: { email: "" },
  });

  const resetForm = useForm<ResetPasswordInput>({
    resolver: zodResolver(resetPasswordSchema),
    defaultValues: { email: "", otp: "", newPassword: "", confirmPassword: "" },
  });

  const onLogin = async (values: AdminLoginInput) => {
    setServerError(null);
    try {
      await adminApiFetch("/api/admin/auth/login", {
        method: "POST",
        body: JSON.stringify(values),
      });
      router.replace("/dashboard");
      router.refresh();
    } catch (err) {
      setServerError(
        err instanceof AdminApiError
          ? err.message
          : "Unable to sign in. Please check your credentials."
      );
    }
  };

  const onForgot = async (values: ForgotPasswordInput) => {
    setServerError(null);
    try {
      await adminApiFetch("/api/admin/auth/forgot-password", {
        method: "POST",
        body: JSON.stringify(values),
      });
      setRecoveryEmail(values.email);
      resetForm.setValue("email", values.email);
      setMode("reset");
    } catch (err) {
      setServerError(
        err instanceof AdminApiError
          ? err.message
          : "Unable to initiate password recovery."
      );
    }
  };

  const onReset = async (values: ResetPasswordInput) => {
    setServerError(null);
    try {
      await adminApiFetch("/api/admin/auth/verify-otp", {
        method: "POST",
        body: JSON.stringify({ email: values.email, otp: values.otp }),
      });
      await adminApiFetch("/api/admin/auth/reset-password", {
        method: "POST",
        body: JSON.stringify(values),
      });
      setMode("done");
    } catch (err) {
      setServerError(
        err instanceof AdminApiError
          ? err.message
          : "Unable to verify code or reset password."
      );
    }
  };

  return (
    <div className="flex min-h-screen flex-col items-center justify-center bg-[#F8F9F7] px-4 py-10">
      <div className="w-full max-w-md space-y-6">
        <div className="flex flex-col items-center text-center">
          <div className="mb-3 flex h-16 w-16 items-center justify-center rounded-2xl border border-[#E5E9E5] bg-white p-2 shadow-xs">
            <img
              src="/logos/shiromeda-mark.png"
              alt="Shiromeda Logo"
              className="h-full w-full object-contain"
            />
          </div>
          <h1 className="text-2xl font-bold tracking-tight text-[#202820]">
            Shiromeda Admin
          </h1>
          <p className="mt-1 text-sm text-[#737B75]">
            Marketplace Governance &amp; Financial Administration
          </p>
        </div>

        <Card className="bg-white">
          <CardContent className="p-6 sm:p-7">
            {serverError ? (
              <div className="mb-4 rounded-xl border border-[#D64545]/30 bg-[#D64545]/8 px-3.5 py-2.5 text-xs font-medium text-[#B42B2B]">
                {serverError}
              </div>
            ) : null}

            {mode === "login" ? (
              <form
                onSubmit={loginForm.handleSubmit(onLogin)}
                className="space-y-4"
              >
                <div>
                  <label className="mb-1.5 block text-xs font-semibold text-[#202820]">
                    Administrator Email
                  </label>
                  <div className="relative">
                    <Mail className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-[#737B75]" />
                    <Input
                      type="email"
                      autoComplete="email"
                      placeholder="admin@shiromeda.et"
                      className="pl-9"
                      {...loginForm.register("email")}
                    />
                  </div>
                  {loginForm.formState.errors.email ? (
                    <p className="mt-1 text-xs text-[#D64545]">
                      {loginForm.formState.errors.email.message}
                    </p>
                  ) : null}
                </div>

                <div>
                  <label className="mb-1.5 block text-xs font-semibold text-[#202820]">
                    Password
                  </label>
                  <div className="relative">
                    <Lock className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-[#737B75]" />
                    <Input
                      type={showPassword ? "text" : "password"}
                      autoComplete="current-password"
                      placeholder="Enter your password"
                      className="pl-9 pr-10"
                      {...loginForm.register("password")}
                    />
                    <button
                      type="button"
                      onClick={() => setShowPassword((s) => !s)}
                      className="absolute right-3 top-1/2 -translate-y-1/2 text-[#737B75] hover:text-[#202820]"
                      aria-label={showPassword ? "Hide password" : "Show password"}
                    >
                      {showPassword ? (
                        <EyeOff className="h-4 w-4" />
                      ) : (
                        <Eye className="h-4 w-4" />
                      )}
                    </button>
                  </div>
                  {loginForm.formState.errors.password ? (
                    <p className="mt-1 text-xs text-[#D64545]">
                      {loginForm.formState.errors.password.message}
                    </p>
                  ) : null}
                </div>

                <div className="flex items-center justify-between text-xs">
                  <label className="flex cursor-pointer items-center gap-2 text-[#202820]">
                    <input
                      type="checkbox"
                      className="accent-[#0E4B30]"
                      {...loginForm.register("rememberSession")}
                    />
                    <span>Remember session (7 days)</span>
                  </label>
                  <button
                    type="button"
                    onClick={() => {
                      setServerError(null);
                      setMode("forgot");
                    }}
                    className="font-semibold text-[#0E4B30] hover:underline cursor-pointer"
                  >
                    Forgot password?
                  </button>
                </div>

                <Button
                  type="submit"
                  size="lg"
                  className="w-full"
                  loading={loginForm.formState.isSubmitting}
                >
                  <ShieldCheck className="h-4 w-4" />
                  Sign In to Console
                </Button>
              </form>
            ) : null}

            {mode === "forgot" ? (
              <form
                onSubmit={forgotForm.handleSubmit(onForgot)}
                className="space-y-4"
              >
                <button
                  type="button"
                  onClick={() => {
                    setServerError(null);
                    setMode("login");
                  }}
                  className="inline-flex items-center gap-1.5 text-xs font-medium text-[#737B75] hover:text-[#0E4B30] cursor-pointer"
                >
                  <ArrowLeft className="h-3.5 w-3.5" />
                  Back to Login
                </button>
                <div>
                  <h2 className="text-base font-semibold text-[#202820]">
                    Admin Password Recovery
                  </h2>
                  <p className="mt-1 text-xs text-[#737B75]">
                    Enter your administrator email to receive a 6-digit OTP verification code.
                  </p>
                </div>
                <div>
                  <label className="mb-1.5 block text-xs font-semibold text-[#202820]">
                    Administrator Email
                  </label>
                  <Input
                    type="email"
                    placeholder="admin@shiromeda.et"
                    {...forgotForm.register("email")}
                  />
                  {forgotForm.formState.errors.email ? (
                    <p className="mt-1 text-xs text-[#D64545]">
                      {forgotForm.formState.errors.email.message}
                    </p>
                  ) : null}
                </div>
                <Button
                  type="submit"
                  size="lg"
                  className="w-full"
                  loading={forgotForm.formState.isSubmitting}
                >
                  Send Verification Code
                </Button>
              </form>
            ) : null}

            {mode === "reset" ? (
              <form
                onSubmit={resetForm.handleSubmit(onReset)}
                className="space-y-4"
              >
                <button
                  type="button"
                  onClick={() => {
                    setServerError(null);
                    setMode("forgot");
                  }}
                  className="inline-flex items-center gap-1.5 text-xs font-medium text-[#737B75] hover:text-[#0E4B30] cursor-pointer"
                >
                  <ArrowLeft className="h-3.5 w-3.5" />
                  Change Email
                </button>
                <div>
                  <h2 className="text-base font-semibold text-[#202820]">
                    Verify OTP &amp; Reset Password
                  </h2>
                  <p className="mt-1 text-xs text-[#737B75]">
                    Enter the 6-digit code sent to <strong>{recoveryEmail}</strong>.
                  </p>
                </div>
                <div>
                  <label className="mb-1.5 block text-xs font-semibold text-[#202820]">
                    6-Digit OTP Code
                  </label>
                  <Input
                    maxLength={6}
                    inputMode="numeric"
                    placeholder="123456"
                    {...resetForm.register("otp")}
                  />
                  {resetForm.formState.errors.otp ? (
                    <p className="mt-1 text-xs text-[#D64545]">
                      {resetForm.formState.errors.otp.message}
                    </p>
                  ) : null}
                </div>
                <div>
                  <label className="mb-1.5 block text-xs font-semibold text-[#202820]">
                    New Password
                  </label>
                  <Input
                    type="password"
                    placeholder="Min. 10 characters with mixed case & numbers"
                    {...resetForm.register("newPassword")}
                  />
                  {resetForm.formState.errors.newPassword ? (
                    <p className="mt-1 text-xs text-[#D64545]">
                      {resetForm.formState.errors.newPassword.message}
                    </p>
                  ) : null}
                </div>
                <div>
                  <label className="mb-1.5 block text-xs font-semibold text-[#202820]">
                    Confirm Password
                  </label>
                  <Input
                    type="password"
                    placeholder="Re-enter new password"
                    {...resetForm.register("confirmPassword")}
                  />
                  {resetForm.formState.errors.confirmPassword ? (
                    <p className="mt-1 text-xs text-[#D64545]">
                      {resetForm.formState.errors.confirmPassword.message}
                    </p>
                  ) : null}
                </div>
                <Button
                  type="submit"
                  size="lg"
                  className="w-full"
                  loading={resetForm.formState.isSubmitting}
                >
                  Reset Admin Password
                </Button>
              </form>
            ) : null}

            {mode === "done" ? (
              <div className="space-y-4 py-4 text-center">
                <div className="mx-auto flex h-12 w-12 items-center justify-center rounded-full bg-[#218653]/10 text-[#0E4B30]">
                  <CheckCircle2 className="h-6 w-6" />
                </div>
                <h2 className="text-base font-semibold text-[#202820]">
                  Password Updated
                </h2>
                <p className="text-xs text-[#737B75]">
                  Your administrator password has been securely updated.
                </p>
                <Button
                  className="w-full"
                  onClick={() => {
                    setServerError(null);
                    setMode("login");
                  }}
                >
                  Return to Login
                </Button>
              </div>
            ) : null}
          </CardContent>
        </Card>

        <p className="text-center text-xs text-[#737B75]">
          Protected by backend RBAC &amp; HTTP-only session security. Never share
          administrator credentials.
        </p>
      </div>
    </div>
  );
}
