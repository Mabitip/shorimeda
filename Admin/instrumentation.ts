export async function register() {
  if (process.env.NEXT_RUNTIME === "nodejs") {
    console.info("[Shiromeda Instrumentation] Node.js server runtime initialized.");
  }
}
