// Deleting the signed-in account. Its profile, goals, weigh-ins, meals,
// health readings and AI call counts all go with it, by their foreign keys
// (on delete cascade); the app then clears its own copy.
import { fail } from "../_shared/http.ts";

export interface Deps {
  /** Deletes the account. Null when Auth did, else its error code. */
  deleteUser(userId: string): Promise<string | null>;
  log(event: Record<string, unknown>): void;
}

export async function deleteAccount(
  req: Request,
  userId: string,
  deps: Deps,
): Promise<Response> {
  if (req.method !== "POST") return fail(405, "method_not_allowed");
  const error = await deps.deleteUser(userId);
  // Asked again after the first answer got lost: it's gone, as they wanted.
  if (error !== null && error !== "user_not_found") {
    deps.log({ event: "not_deleted" });
    return fail(502, "not_deleted");
  }
  deps.log({ event: error === null ? "deleted" : "already_gone" });
  return Response.json({ deleted: true });
}
