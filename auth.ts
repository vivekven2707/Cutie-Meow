import { supabaseServer } from "@/lib/supabase-server";
import { supabaseAdmin } from "@/lib/supabase-admin";
export async function requireUser(req?: Request) {
  const authorization = req?.headers.get("authorization") || "";
  const bearer = authorization.match(/^Bearer\s+(.+)$/i)?.[1];
  if (bearer) {
    const { data, error } = await supabaseAdmin.auth.getUser(bearer);
    if (error || !data.user) throw new Error("UNAUTHENTICATED");
    return data.user;
  }
  const supabase = await supabaseServer();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) throw new Error("UNAUTHENTICATED");
  return user;
}
export function isAdmin(email?: string) {
  const list = (process.env.ADMIN_EMAILS || "").split(",").map(x => x.trim().toLowerCase());
  return !!email && list.includes(email.toLowerCase());
}