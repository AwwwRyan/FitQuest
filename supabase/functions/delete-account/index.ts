// POST {} -> 204 (API.md "delete-account"). Logic in handler.ts.
import { handle } from "./handler.ts";

Deno.serve((req) => handle(req));
