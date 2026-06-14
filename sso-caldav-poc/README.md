# Roundcube ⇄ Nextcloud CalDAV over Keycloak SSO — feasibility PoC

**Question:** with Keycloak SSO (one client for Nextcloud, one for Roundcube),
can Roundcube reach the Nextcloud **CalDAV** server using the **access token**
from the SSO session, so the same realm user sees their Nextcloud calendar in
Roundcube?

**Short answer:** **Yes — the Nextcloud (sabre/dav) CalDAV server accepts an
OAuth2/OIDC Bearer access token**, *provided* the `user_oidc` app is installed
and configured to validate that token, and the token's **audience** includes the
Nextcloud client. This was proven end‑to‑end against **Nextcloud 34** running
from this source tree (no Nextcloud container needed). The remaining work is on
the **Roundcube side**: Roundcube can obtain the token natively, but its CalDAV
calendar plugins authenticate with user/password by default, so forwarding the
Bearer token to the CalDAV backend needs a small amount of glue.

---

## What was actually tested (and the results)

A real `Nextcloud 34.0.0` was installed from this repo (SQLite, PHP built‑in
server), `user_oidc` was added, and a **mock OIDC provider** (pure PHP + OpenSSL,
standing in for Keycloak) issued **RS256‑signed JWTs**. Every request below is a
plain `curl` to the live CalDAV endpoint.

| # | Request | Auth | Result | Meaning |
|---|---------|------|--------|---------|
| 1 | `PROPFIND /remote.php/dav/calendars/alice/` | `Basic alice:pw` | **207** | CalDAV works (baseline) |
| 2 | same | `Bearer <random>` | **401** | Unknown/foreign token rejected by core |
| 3 | `GET /ocs/v2.php/cloud/user` | `Bearer <JWT>` | **200**, `id=alice` | JWT validated → logged in as the realm user |
| 4 | `PROPFIND .../calendars/alice/` | `Bearer <JWT>` | **207**, lists *Personal*, *Contact birthdays* | **CalDAV via SSO token ✔** |
| 5 | same | `Bearer <JWT aud=roundcube-client only>` | **401** | Audience mismatch rejected |
| 6 | same | `Bearer <expired JWT>` | **401** | Expiry enforced |
| 7 | `PUT .../personal/sso-test-123.ics` | `Bearer <JWT>` | **201** | Create event via token (write) |
| 8 | `GET .../personal/sso-test-123.ics` | `Bearer <JWT>` | **200** | Read event back |

Tests 5 and 6 prove the validation is genuine (not an auth bypass): the same
endpoint rejects a token with the wrong `aud` or a past `exp`.

---

## Why it works — the exact code path in this repo

1. **DAV registers a Bearer backend.** `apps/dav/lib/Server.php` adds
   `apps/dav/lib/Connector/Sabre/BearerAuth.php` to the sabre/dav auth chain.
2. **Core alone does NOT accept foreign tokens.** `BearerAuth::validateBearerToken()`
   just calls `IUserSession::tryTokenLogin()`
   (`lib/private/User/Session.php`), which runs `loginWithToken()` against
   Nextcloud's **own** token database (app passwords / the `oauth2` provider app).
   A Keycloak JWT isn't there ⇒ **401** (Test 2).
3. **`user_oidc` teaches Nextcloud to validate the IdP token.** Its user backend
   (`apps/user_oidc/lib/User/Backend.php`, ~line 305‑311) reads the
   `Authorization: Bearer` header and, for each provider with
   `checkBearer = 1`, runs the `IBearerTokenValidator`s:
   - `SelfEncodedValidator` (for JWT access tokens) verifies: **signature** via
     the provider's **JWKS**, `iss` == discovery issuer, `exp` not past, and
     `aud`/`azp` contains the provider **client id**, then maps a claim
     (default `sub`) to a Nextcloud user id.
   - `UserInfoValidator` (for opaque tokens) calls the IdP **userinfo** endpoint.
   On success the request is authenticated as that user and the normal CalDAV
   ACLs apply (Tests 3, 4, 7, 8).

`user_oidc` validates **at the realm level, not per client** — a token minted
for the *Roundcube* client is accepted as long as the audience/issuer checks pass.

---

## The one real gotcha: token **audience**

By default Keycloak puts only the **requesting** client in the token
(`aud`/`azp` = the Roundcube client). Nextcloud's `user_oidc` checks that its own
client id is in `aud`, so a stock Roundcube token is rejected (**Test 5**). Fixes,
best first:

1. **Keycloak "Audience" mapper** on the Roundcube client (or a client scope) that
   adds the **Nextcloud client id** to `aud`. (Modeled here: the test token has
   `azp=roundcube-client` but `aud` includes `nextcloud-client`.)
2. **RFC 8693 Token Exchange** — Roundcube exchanges its token for one scoped to
   Nextcloud before each CalDAV call.
3. **Relax the check** (lab/PoC only):
   `occ config:system:set user_oidc selfencoded_bearer_validation_audience_check --value=false`.

---

## Roundcube side (not runnable here — no container images in this sandbox)

- Roundcube ≥ 1.5 has **native OAuth2/OIDC** login (IMAP/SMTP XOAUTH2); after
  login the access token lives in the Roundcube session.
- Roundcube has **no built‑in calendar**; CalDAV comes from plugins
  (`kolab/calendar` caldav driver, the `texxasrulez`/`cociweb` calendar forks,
  `nextcloud_calendar`, etc.). These authenticate to the CalDAV server with
  **username/password** by default.
- So the missing piece is **forwarding the session's Bearer token** into the
  CalDAV HTTP client. Proven community precedent exists for the DAV‑with‑bearer
  half: `rcmcarddav` (CardDAV) syncing Nextcloud address books via bearer tokens
  under LemonLDAP SSO.
- Practical options: a small Roundcube plugin/driver patch that injects
  `Authorization: Bearer <session access token>` into the CalDAV requests, or a
  reverse proxy that swaps the user's session for a Nextcloud‑scoped token.

---

## Environment note

This sandbox **cannot pull container images** (Docker Hub, GHCR and ECR blob
CDNs all return HTTP 403), so a Keycloak+Nextcloud+Roundcube compose stack could
not run. Instead the **real Nextcloud in this repo** was driven from source and
Keycloak was replaced by a minimal signed‑JWT issuer — which tests the *actual*
`apps/dav` + `user_oidc` code rather than a black box.

See `REPRODUCE.md`/`setup.sh` for the exact steps and `test-matrix.sh` for the
curl matrix above.
