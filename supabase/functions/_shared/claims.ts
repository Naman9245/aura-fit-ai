// Who a request is from, by its verified sign-in token.

/**
 * The account behind a token's claims, or null when there's none that may
 * spend AI calls: no token, one that isn't a user's, or an anonymous
 * sign-in, which anyone can make as many of as they like.
 *
 * Takes the raw claims (`ctx.jwtClaims`). `ctx.userClaims` leaves
 * `is_anonymous` out, so a check on that lets every anonymous sign-in in.
 *
 * The database's own rules read a token with no `is_anonymous` as an
 * account's, so this does too. Any other value than false is a no.
 */
export function accountOf(
  claims: Record<string, unknown> | null | undefined,
): string | null {
  if (!claims || claims.role !== "authenticated") return null;
  if ((claims.is_anonymous ?? false) !== false) return null;
  return typeof claims.sub === "string" && claims.sub !== ""
    ? claims.sub
    : null;
}
