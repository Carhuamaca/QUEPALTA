// Vercel serverless endpoint. Only the Supabase anon/publishable key is exposed to browsers.
// Never put SUPABASE_SERVICE_ROLE_KEY or other server secrets in this response.
module.exports = function handler(req, res) {
  if (req.method !== "GET" && req.method !== "HEAD") {
    res.setHeader("Allow", "GET, HEAD");
    return res.status(405).end();
  }

  const config = {
    SUPABASE_URL: process.env.SUPABASE_URL || "",
    SUPABASE_ANON_KEY: process.env.SUPABASE_ANON_KEY || process.env.SUPABASE_PUBLISHABLE_KEY || "",
    SUPPORT_EMAIL: process.env.SUPPORT_EMAIL || "",
    AUTH_EMAIL_READY: process.env.AUTH_EMAIL_READY === "true"
  };

  res.setHeader("Content-Type", "application/javascript; charset=utf-8");
  res.setHeader("Cache-Control", "no-store, max-age=0, must-revalidate");
  res.setHeader("X-Content-Type-Options", "nosniff");
  return res.status(200).send("window.QUEPALTA_CONFIG = " + JSON.stringify(config) + ";");
};
