// POST { purchase_token } -> { pro, expires_at } (API.md "verify-purchase", D-117)
import { handle } from "./handler.ts";

Deno.serve((req) => handle(req));
