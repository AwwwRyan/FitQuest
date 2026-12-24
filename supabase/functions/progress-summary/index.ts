// POST { range, targets? } -> { insights, period_start, created_at } (API.md "progress-summary", D-017, D-104, D-105)
import { handle } from "./handler.ts";

Deno.serve((req) => handle(req));
