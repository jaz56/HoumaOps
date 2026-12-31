// Everything that talks to the API or to the browser's storage.

export const HOUMAS = [
  "la-marsa",
  "ariana",
  "charguia",
  "le-bardo",
  "ben-arous",
  "el-menzah",
] as const;
export const SERVICES = ["water", "power", "internet"] as const;
export type Houma = (typeof HOUMAS)[number];
export type Service = (typeof SERVICES)[number];

export type Status = {
  houma: Houma;
  service: Service;
  state: "up" | "down";
  budget_remaining: number;
  mttr_minutes: number | null;
};
export type Incident = {
  houma: Houma;
  service: Service;
  started_at: string;
  ended_at: string | null;
  demo: boolean;
};
export type Snapshot = { status: Status[]; incidents: Incident[]; at: number };
type Report = { id: string; houma: Houma; service: Service; up: boolean; at: string };
export type Result = { report: Report; trace: string | null }; // null: refused

function read<T>(key: string, fallback: T): T {
  try {
    return JSON.parse(localStorage.getItem(key) ?? "") as T;
  } catch {
    return fallback; // missing or damaged
  }
}
const write = (key: string, value: unknown) => localStorage.setItem(key, JSON.stringify(value));

// ---- State of the houmas ----

export const savedSnapshot = () => read<Snapshot | null>("snapshot", null);

async function get<T>(path: string): Promise<T> {
  const response = await fetch(`/api${path}`, { signal: AbortSignal.timeout(4000) });
  if (!response.ok) throw new Error(`${path}: HTTP ${response.status}`);
  return response.json();
}

export async function fetchSnapshot(): Promise<Snapshot> {
  const [status, incidents] = await Promise.all([
    get<Status[]>("/status"),
    get<Incident[]>("/incidents"),
  ]);
  const snapshot = { status, incidents, at: Date.now() };
  write("snapshot", snapshot);
  return snapshot;
}

// ---- State of HoumaOps itself ----

const LIMIT = 0.01; // our SLO allows 1% of errors, the same limit as the deployment gate

// What is left of our own error budget: 0 exactly when the gate refuses, otherwise 0.01 to 1.
// It does not need the database: nginx asks Prometheus.
export async function fetchSelf(): Promise<number> {
  const response = await fetch("/self", { signal: AbortSignal.timeout(4000) });
  if (!response.ok) throw new Error(`/self: HTTP ${response.status}`);
  const { data } = await response.json();
  // Without traffic there is no ratio (empty or NaN): nothing was spent, and the gate accepts.
  const errors = Number(data.result[0]?.value[1] ?? 0) || 0;
  return errors > LIMIT ? 0 : Math.max(0.01, 1 - errors / LIMIT);
}

// ---- Reports: always queued first, then sent ----

export const queue = () => read<Report[]>("queue", []);

export function addReport(houma: Houma, service: Service, up: boolean) {
  // "at" is the time of the tap, even if the report leaves hours later.
  const report = { id: crypto.randomUUID(), houma, service, up, at: new Date().toISOString() };
  write("queue", [...queue(), report]);
}

// A random number for this browser. It says nothing about the person.
function reporter() {
  const id = read<string | null>("reporter", null) ?? crypto.randomUUID();
  write("reporter", id);
  return id;
}

// Sends the oldest report first and stops at the first failure: the rest waits.
// The lock stops two tabs from sending the same queue at the same time.
export function sendQueue(): Promise<Result[]> {
  return navigator.locks.request("queue", async () => {
    const results: Result[] = [];
    for (let report = queue()[0]; report; report = queue()[0]) {
      const { id, ...event } = report;
      const response = await fetch("/api/reports", {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ ...event, reporter: reporter() }),
        signal: AbortSignal.timeout(10_000),
      }).catch(() => null);
      // 422 is final, for example older than 24 h. Any other failure is worth a retry.
      if (!response || (!response.ok && response.status !== 422)) break;
      write(
        "queue",
        queue().filter((waiting) => waiting.id !== id),
      );
      results.push({
        report,
        trace: response.ok ? (response.headers.get("X-Trace-Id") ?? "") : null,
      });
    }
    return results;
  });
}
