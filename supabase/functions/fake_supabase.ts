// Test-only stand-in for the Supabase client: any query chain resolves to `resolve(table, ops)`.
// Writes and RPC calls are recorded in `log`. Not imported by any function.
import type { SupabaseClient } from "npm:@supabase/supabase-js@2";

export type Op = { m: string; a: unknown[] };

export function fakeClient(
  resolve: (table: string, ops: Op[]) => unknown,
  rpc: Record<string, (args: Record<string, unknown>) => unknown>,
  log: string[],
): SupabaseClient {
  const from = (table: string) => {
    const ops: Op[] = [];
    const chain: unknown = new Proxy({}, {
      get(_t, k) {
        if (k === "then") {
          return (ok: (v: unknown) => unknown, bad: (e: unknown) => unknown) =>
            Promise.resolve().then(() => ({ data: resolve(table, ops), error: null })).then(ok, bad);
        }
        return (...a: unknown[]) => {
          ops.push({ m: String(k), a });
          if (["insert", "upsert", "update"].includes(String(k))) log.push(`${table}.${String(k)}`);
          return chain;
        };
      },
    });
    return chain;
  };
  return {
    from,
    rpc: (name: string, args: Record<string, unknown>) => {
      log.push(`rpc.${name}`);
      return Promise.resolve({ data: rpc[name]?.(args) ?? null, error: null });
    },
    // App users always sign in with Google (free tries are keyed to that identity, D-121).
    auth: { getUser: () => Promise.resolve({ data: { user: { id: "u1", identities: [{ provider: "google", id: "g1" }] } }, error: null }) },
  } as unknown as SupabaseClient;
}

/** day_totals rows for every date in [p_from, p_to]; `logged` marks them all as logged or not. */
export function dayRows(args: Record<string, unknown>, logged: boolean) {
  const out = [];
  for (let d = new Date(`${args.p_from}T00:00:00Z`); d <= new Date(`${args.p_to}T00:00:00Z`); d.setUTCDate(d.getUTCDate() + 1)) {
    out.push({
      day: d.toISOString().slice(0, 10), logged, meals: logged ? 2 : 0, kcal: logged ? 1900 : 0, protein_g: logged ? 100 : 0,
      water_ml: 0, sleep_min: null, weighed: false, trained: logged, workouts: logged ? 1 : 0, cardio_km: 0, run_km: 0, steps: null,
    });
  }
  return out;
}

export const post = (body: unknown) =>
  new Request("http://localhost/", { method: "POST", headers: { Authorization: "Bearer t" }, body: JSON.stringify(body) });
