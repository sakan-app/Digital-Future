// Public settings for the browser: GET /api/config
// Only public values (the Supabase URL and publishable key); never the secret key.
export async function onRequestGet({ env }) {
  const accounts = Boolean(env.SUPABASE_URL && env.SUPABASE_PUBLISHABLE_KEY && env.SUPABASE_SECRET_KEY);
  return new Response(
    JSON.stringify({
      accounts,
      supabaseUrl: accounts ? env.SUPABASE_URL : null,
      supabasePublishableKey: accounts ? env.SUPABASE_PUBLISHABLE_KEY : null,
      monthlyLimit: Number(env.LETTER_LIMIT_PER_MONTH) || 3,
    }),
    { headers: { "Content-Type": "application/json", "Cache-Control": "no-store", "X-Content-Type-Options": "nosniff" } },
  );
}
