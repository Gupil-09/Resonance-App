import { createClient } from "npm:@supabase/supabase-js@2";

const JSON_HEADERS = {
  "Content-Type": "application/json",
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(status: number, payload: Record<string, unknown>): Response {
  return new Response(JSON.stringify(payload), {
    status,
    headers: JSON_HEADERS,
  });
}

function getBearerToken(req: Request): string | null {
  const header = req.headers.get("Authorization") ?? "";
  if (!header.startsWith("Bearer ")) return null;
  const token = header.slice("Bearer ".length).trim();
  return token.length > 0 ? token : null;
}

function unique(ids: (string | null | undefined)[]): string[] {
  return Array.from(new Set(ids.filter((value): value is string => Boolean(value))));
}

function errorText(error: unknown): string {
  if (error instanceof Error) return error.message;
  try {
    return JSON.stringify(error);
  } catch {
    return String(error);
  }
}

async function runStep(
  label: string,
  op: () => Promise<void>,
  warnings: string[],
): Promise<void> {
  try {
    await op();
  } catch (error) {
    warnings.push(`${label}: ${errorText(error)}`);
  }
}

async function deleteByIds(
  client: ReturnType<typeof createClient>,
  table: string,
  column: string,
  ids: string[],
): Promise<void> {
  if (ids.length === 0) return;
  const { error } = await client
    .from(table)
    .delete()
    .in(column, ids);
  if (error) throw error;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: JSON_HEADERS });
  }

  if (req.method !== "POST") {
    return json(405, { error: "Method not allowed" });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")?.trim();
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")?.trim();
  if (!supabaseUrl || !serviceRoleKey) {
    return json(500, { error: "Missing SUPABASE_URL or SUPABASE_SERVICE_ROLE_KEY" });
  }

  const accessToken = getBearerToken(req);
  if (!accessToken) {
    return json(401, { error: "Missing Bearer token" });
  }

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: {
      autoRefreshToken: false,
      persistSession: false,
    },
  });

  const warnings: string[] = [];

  const { data: authData, error: authError } = await admin.auth.getUser(accessToken);
  if (authError || !authData?.user) {
    return json(401, { error: "Invalid or expired token", details: authError?.message });
  }

  const authUserId = authData.user.id;

  let publicUserIds: string[] = [];
  await runStep("load public user ids", async () => {
    const { data, error } = await admin
      .from("users")
      .select("id, auth_id")
      .or(`auth_id.eq.${authUserId},id.eq.${authUserId}`);

    if (error) throw error;
    publicUserIds = unique((data ?? []).map((row) => row.id as string | null));
  }, warnings);

  const candidateUserIds = unique([authUserId, ...publicUserIds]);

  let authorIds: string[] = [];
  await runStep("load author ids", async () => {
    const { data, error } = await admin
      .from("authors")
      .select("id, user_id")
      .in("user_id", candidateUserIds);
    if (error) throw error;
    authorIds = unique((data ?? []).map((row) => row.id as string | null));
  }, warnings);

  let listenerIds: string[] = [];
  await runStep("load listener ids", async () => {
    const { data, error } = await admin
      .from("listeners")
      .select("id, user_id")
      .in("user_id", candidateUserIds);
    if (error) throw error;
    listenerIds = unique((data ?? []).map((row) => row.id as string | null));
  }, warnings);

  let bookIds: string[] = [];
  await runStep("load authored book ids", async () => {
    if (authorIds.length === 0) return;
    const { data, error } = await admin
      .from("books")
      .select("id")
      .in("author_id", authorIds);
    if (error) throw error;
    bookIds = unique((data ?? []).map((row) => row.id as string | null));
  }, warnings);

  let verificationIds: string[] = [];
  await runStep("load verification ids", async () => {
    if (authorIds.length === 0) return;
    const { data, error } = await admin
      .from("author_verifications")
      .select("id")
      .in("author_id", authorIds);
    if (error) throw error;
    verificationIds = unique((data ?? []).map((row) => row.id as string | null));
  }, warnings);

  let publishedBookIds: string[] = [];
  await runStep("load published book ids by author", async () => {
    if (authorIds.length === 0) return;
    const { data, error } = await admin
      .from("published_books")
      .select("id")
      .in("author_id", authorIds);
    if (error) throw error;
    publishedBookIds = unique([
      ...publishedBookIds,
      ...(data ?? []).map((row) => row.id as string | null),
    ]);
  }, warnings);

  await runStep("load published book ids by source book", async () => {
    if (bookIds.length === 0) return;
    const { data, error } = await admin
      .from("published_books")
      .select("id")
      .in("book_id", bookIds);
    if (error) throw error;
    publishedBookIds = unique([
      ...publishedBookIds,
      ...(data ?? []).map((row) => row.id as string | null),
    ]);
  }, warnings);

  // User-linked cleanup
  await runStep("delete user_blocks(blocker_user_id)", () => deleteByIds(admin, "user_blocks", "blocker_user_id", candidateUserIds), warnings);
  await runStep("delete user_blocks(blocked_user_id)", () => deleteByIds(admin, "user_blocks", "blocked_user_id", candidateUserIds), warnings);
  await runStep("delete content_reports(reporter_user_id)", () => deleteByIds(admin, "content_reports", "reporter_user_id", candidateUserIds), warnings);
  await runStep("delete content_reports(reported_user_id)", () => deleteByIds(admin, "content_reports", "reported_user_id", candidateUserIds), warnings);
  await runStep("delete user_follows(follower_user_id)", () => deleteByIds(admin, "user_follows", "follower_user_id", candidateUserIds), warnings);
  await runStep("delete admins(user_id)", () => deleteByIds(admin, "admins", "user_id", candidateUserIds), warnings);

  // Listener-linked cleanup
  await runStep("delete play_history(listener_id)", () => deleteByIds(admin, "play_history", "listener_id", listenerIds), warnings);
  await runStep("delete bookmarks(listener_id)", () => deleteByIds(admin, "bookmarks", "listener_id", listenerIds), warnings);
  await runStep("delete reviews(listener_id)", () => deleteByIds(admin, "reviews", "listener_id", listenerIds), warnings);
  await runStep("delete library_items(listener_id)", () => deleteByIds(admin, "library_items", "listener_id", listenerIds), warnings);

  // Author-linked cleanup
  await runStep("delete admin_reviews(verification_id)", () => deleteByIds(admin, "admin_reviews", "verification_id", verificationIds), warnings);
  await runStep("delete ai_analysis_results(verification_id)", () => deleteByIds(admin, "ai_analysis_results", "verification_id", verificationIds), warnings);
  await runStep("delete verification_documents(verification_id)", () => deleteByIds(admin, "verification_documents", "verification_id", verificationIds), warnings);
  await runStep("delete author_notifications(related_verification_id)", () => deleteByIds(admin, "author_notifications", "related_verification_id", verificationIds), warnings);
  await runStep("delete author_notifications(author_id)", () => deleteByIds(admin, "author_notifications", "author_id", authorIds), warnings);
  await runStep("delete author_verifications(author_id)", () => deleteByIds(admin, "author_verifications", "author_id", authorIds), warnings);
  await runStep("delete generation_jobs(book_id)", () => deleteByIds(admin, "generation_jobs", "book_id", bookIds), warnings);
  await runStep("delete generation_jobs(author_id)", () => deleteByIds(admin, "generation_jobs", "author_id", authorIds), warnings);
  await runStep("delete analytics_events(author_id)", () => deleteByIds(admin, "analytics_events", "author_id", authorIds), warnings);
  await runStep("delete analytics_daily(author_id)", () => deleteByIds(admin, "analytics_daily", "author_id", authorIds), warnings);
  await runStep("delete user_follows(author_id)", () => deleteByIds(admin, "user_follows", "author_id", authorIds), warnings);

  // Published/book-linked cleanup
  await runStep("delete play_history(published_book_id)", () => deleteByIds(admin, "play_history", "published_book_id", publishedBookIds), warnings);
  await runStep("delete bookmarks(published_book_id)", () => deleteByIds(admin, "bookmarks", "published_book_id", publishedBookIds), warnings);
  await runStep("delete reviews(published_book_id)", () => deleteByIds(admin, "reviews", "published_book_id", publishedBookIds), warnings);
  await runStep("delete library_items(published_book_id)", () => deleteByIds(admin, "library_items", "published_book_id", publishedBookIds), warnings);
  await runStep("delete published_books(id)", () => deleteByIds(admin, "published_books", "id", publishedBookIds), warnings);
  await runStep("delete published_books(author_id)", () => deleteByIds(admin, "published_books", "author_id", authorIds), warnings);
  await runStep("delete chapters(book_id)", () => deleteByIds(admin, "chapters", "book_id", bookIds), warnings);
  await runStep("delete books(author_id)", () => deleteByIds(admin, "books", "author_id", authorIds), warnings);

  // Base profile rows
  await runStep("delete listeners(id)", () => deleteByIds(admin, "listeners", "id", listenerIds), warnings);
  await runStep("delete listeners(user_id)", () => deleteByIds(admin, "listeners", "user_id", candidateUserIds), warnings);
  await runStep("delete authors(id)", () => deleteByIds(admin, "authors", "id", authorIds), warnings);
  await runStep("delete authors(user_id)", () => deleteByIds(admin, "authors", "user_id", candidateUserIds), warnings);
  await runStep("delete users(id)", () => deleteByIds(admin, "users", "id", publicUserIds), warnings);
  await runStep("delete users(auth_id)", () => deleteByIds(admin, "users", "auth_id", [authUserId]), warnings);

  const { error: deleteAuthError } = await admin.auth.admin.deleteUser(authUserId);
  if (deleteAuthError) {
    return json(500, {
      success: false,
      error: deleteAuthError.message,
      authUserId,
      warnings,
    });
  }

  return json(200, {
    success: true,
    authUserId,
    publicUserIds,
    authorIds,
    listenerIds,
    warnings,
  });
});
