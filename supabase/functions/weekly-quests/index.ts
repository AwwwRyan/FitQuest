// POST { targets?: { kcal, protein_g, water_ml } } -> { week_start, quests } (API.md "weekly-quests", D-100..D-102)
import { handle } from "./handler.ts";

Deno.serve((req) => handle(req));
