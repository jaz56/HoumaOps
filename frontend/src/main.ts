// Page state, rendering and events.
import {
  addReport,
  fetchSelf,
  fetchSnapshot,
  HOUMAS,
  type Houma,
  queue,
  type Result,
  SERVICES,
  type Service,
  type Status,
  savedSnapshot,
  sendQueue,
} from "./api";
import { cabinet, house, miniTank } from "./house";
import { type Language, strings } from "./strings";

const BUDGET = 432; // minutes: 1% of 30 days

let snapshot = savedSnapshot();
let budget: number | null = null; // our own error budget left, null when we cannot measure it
let failed = false; // did the last refresh fail?
let open: Houma | null = null;
let service: Service = "water";
let results: Result[] = [];
let language: Language =
  (localStorage.getItem("language") as Language | null) ??
  (navigator.language.startsWith("ar") ? "ar" : "fr");
let t = strings[language];

const $ = (id: string) => document.getElementById(id) as HTMLElement;
const street = $("street");
for (const houma of HOUMAS) {
  street.insertAdjacentHTML(
    "beforeend",
    `<button type="button" class="house" id="house-${houma}" data-houma="${houma}"></button>`,
  );
}
// Not a button: HoumaOps has no services to choose and receives no reports.
street.insertAdjacentHTML("beforeend", `<div class="house" id="house-self" role="img"></div>`);
const detail = document.createElement("section");
detail.id = "detail";
detail.setAttribute("aria-labelledby", "detail-title");

// ---- Small helpers ----

// Touches the page only when something changed: the falling water does not restart
// at each refresh, and the keyboard focus stays where it was.
const shown = new Map<string, string>();
function show(element: HTMLElement, html: string) {
  if (shown.get(element.id) === html) return;
  shown.set(element.id, html);
  const focused = element.contains(document.activeElement) ? document.activeElement?.id : null;
  element.innerHTML = html;
  if (focused) document.getElementById(focused)?.focus();
}

function bar(id: string, text: string | false) {
  $(id).hidden = !text;
  $(id).textContent = text || "";
}

const minutesLeft = (row: Status) => Math.floor(row.budget_remaining * BUDGET);
const duration = (minutes: number) =>
  t.duration(Math.floor(minutes / 60), Math.floor(minutes % 60));
const rows = (houma: Houma) => snapshot?.status.filter((row) => row.houma === houma) ?? [];

// The tank shows the worst service: an average would hide a broken SLO.
function summary(houma: Houma) {
  const services = rows(houma);
  const down = services.filter((row) => row.state === "down").map((row) => row.service);
  if (!services.length) return { worst: null, down };
  return {
    worst: services.reduce((a, b) => (b.budget_remaining < a.budget_remaining ? b : a)),
    down,
  };
}

// ---- Rendering: always from the state above ----

function renderHouse(houma: Houma) {
  const { worst, down } = summary(houma);
  const name = t.houmas[houma];
  const left = worst && minutesLeft(worst);
  const full = worst?.budget_remaining === 1;
  const empty = worst?.budget_remaining === 0;
  const label = () => {
    if (!worst) return "";
    if (full) return t.full;
    return empty ? t.empty(t.services[worst.service]) : t.services[worst.service];
  };
  const button = $(`house-${houma}`);
  button.setAttribute("aria-expanded", String(open === houma));
  button.setAttribute(
    "aria-label",
    [
      !worst && `${name}. ${t.noData}.`,
      worst && (full ? t.tankFull(name) : t.tank(name, t.services[worst.service], left ?? 0)),
      empty && t.tankBroken,
      down.length > 0 && t.tankOutage(down.map((s) => t.services[s]).join(", ")),
    ]
      .filter(Boolean)
      .join(" "),
  );
  show(
    button,
    house(houma, {
      name,
      level: worst?.budget_remaining ?? null,
      minutes: left === null ? "?" : String(left),
      unit: `/ ${BUDGET} ${t.minutes}`,
      label: label(),
      outage: down.length
        ? {
            title: t.outage,
            service: down.length > 1 ? t.severalServices(down.length) : t.services[down[0]],
          }
        : null,
    }),
  );
}

const percent = () => (budget === null ? "?" : `${Math.round(budget * 100)}%`);

function renderSelf() {
  const { unit, label, open, blocked, unknown } = t.self;
  const state = budget === null ? unknown : budget ? open : blocked;
  const left = budget === null ? "" : t.self.left(percent());
  $("house-self").setAttribute("aria-label", `${t.self.about} ${left} ${state.join(" ")}.`);
  show($("house-self"), cabinet({ level: budget, minutes: percent(), unit, label, state }));
}

function renderStrip() {
  $("strip").setAttribute("aria-label", t.strip);
  show(
    $("strip"),
    HOUMAS.map((houma) => {
      const { worst, down } = summary(houma);
      return `<button type="button" id="go-${houma}" data-go="${houma}" class="${down.length ? "alert" : ""}">
        ${miniTank(worst?.budget_remaining ?? null)}
        ${down.length ? `<b class="mark" role="img" aria-label="${t.serviceDown}">!</b>` : ""}
        <b>${worst ? minutesLeft(worst) : "?"}</b><span>${t.houmas[houma]}</span></button>`;
    }).join("") +
      `<button type="button" id="go-self" data-go="self" class="${budget === 0 ? "alert" : ""}">
        ${miniTank(budget)}<b>${percent()}</b><span>HoumaOps</span></button>`,
  );
}

function renderDetail() {
  if (!open) return detail.remove();
  const houma = open;
  const house = $(`house-${houma}`);
  // Right after its house: under it on a phone, next in the Tab order everywhere.
  if (house.nextElementSibling !== detail) house.after(detail);

  const services = SERVICES.map((name) => {
    const row = rows(houma).find((r) => r.service === name);
    const down = row?.state === "down";
    return `<label class="service ${down ? "alert" : ""}">
      <input type="radio" name="service" id="service-${name}" value="${name}" ${name === service ? "checked" : ""}>
      ${miniTank(row?.budget_remaining ?? null)}
      <span><b>${t.services[name]}</b>
      <span><bdi dir="ltr">${row ? minutesLeft(row) : "?"} / ${BUDGET}</bdi> ${t.minutes}</span>
      <span class="state">${row ? (down ? t.serviceDown : t.serviceUp) : t.noData}</span>
      <small>${row?.mttr_minutes != null ? t.mttr(duration(row.mttr_minutes)) : t.noMttr}</small></span></label>`;
  }).join("");

  const date = new Intl.DateTimeFormat(t.locale, {
    day: "numeric",
    month: "long",
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23",
  });
  const incidents = (snapshot?.incidents ?? [])
    .filter((incident) => incident.houma === houma)
    .slice(0, 5)
    .map((incident) => {
      const start = new Date(incident.started_at);
      const end = incident.ended_at && new Date(incident.ended_at);
      return `<li><b>${t.services[incident.service]}</b> <span>${date.format(start)}</span>
        <span>${end ? duration((+end - +start) / 60_000) : t.ongoing}</span></li>`;
    })
    .join("");

  // On the buttons too: on a phone the title can be scrolled away.
  const target = `<small>${t.services[service]}${t.comma}${t.houmas[houma]}</small>`;
  show(
    detail,
    `<h2 id="detail-title">${t.houmas[houma]}</h2>
    <fieldset><legend>${t.chooseService}</legend>${services}</fieldset>
    <div class="actions">
      <button type="button" id="out" data-up="false">${t.out}${target}</button>
      <button type="button" id="back" data-up="true">${t.back}${target}</button>
    </div>
    <div class="incidents"><h3>${t.lastIncidents}</h3>
      ${incidents ? `<ul>${incidents}</ul>` : `<p>${t.noIncident}</p>`}</div>
    <button type="button" id="close">${t.close}</button>`,
  );
}

function renderNotice() {
  // Every refusal, but only the last success: a long queue would fill the screen.
  const lines = results
    .filter(({ trace }, i) => trace === null || i === results.length - 1)
    .map(({ report, trace }) => {
      const what = `${t.houmas[report.houma]}, ${t.services[report.service]}`;
      if (trace === null) return `<p>${t.refused(what)}</p>`;
      // The only text here that comes from outside: checked before it enters the page.
      const id = /^[0-9a-f]{32}$/.test(trace) ? trace : "";
      return `<p>${t.sent(what)}
        ${id && `<span class="trace">${t.trace} <code dir="ltr">${id}</code></span>`}</p>`;
    });
  show(
    $("notice"),
    lines.length
      ? `<div>${lines.join("")}</div>
        <button type="button" id="dismiss" aria-label="${t.close}">×</button>`
      : "",
  );
}

function render() {
  document.documentElement.lang = language === "ar" ? "ar-TN" : "fr";
  document.documentElement.dir = t.dir;
  $("intro").textContent = t.intro;
  $("language").textContent = t.otherLanguage;
  $("language").lang = language === "ar" ? "fr" : "ar-TN";

  const age = snapshot ? Date.now() - snapshot.at : 0;
  const stale = failed || age > 15_000; // three refreshes missed
  bar("demo", !!snapshot?.incidents.some((incident) => incident.demo) && t.demo);
  bar("stale", stale && (snapshot ? t.stale(duration(Math.ceil(age / 60_000))) : t.neverLoaded));
  bar("pending", queue().length > 0 && t.pending(queue().length));
  renderNotice();
  renderStrip();
  HOUMAS.forEach(renderHouse);
  renderSelf();
  renderDetail();
}

// ---- Network ----

let refreshing = false;
let again = false;

// One refresh at a time. A request made meanwhile runs right after, so a report
// sent during a refresh is still followed by fresh data.
async function refresh() {
  if (refreshing) {
    again = true;
    return;
  }
  refreshing = true;
  do {
    again = false;
    // Separately: our own tank must still work when the database is down.
    const [next, own] = await Promise.all([
      fetchSnapshot().catch(() => null),
      fetchSelf().catch(() => null),
    ]);
    failed = !next;
    snapshot = next ?? snapshot; // on a failure, keep the last known state on the screen
    budget = own;
    render();
  } while (again);
  refreshing = false;
}

async function flush() {
  const sent = await sendQueue();
  if (!sent.length) return;
  results = sent;
  render();
  refresh();
}

function wakeUp() {
  if (document.hidden) return;
  refresh();
  flush();
}

setInterval(() => document.hidden || refresh(), 5000);
setInterval(flush, 30_000); // also when hidden: a waiting report should leave early
document.addEventListener("visibilitychange", wakeUp);
window.addEventListener("online", wakeUp);

// ---- Taps ----

// The strip stays on top of the page: stop just under it, or it hides the title.
function scrollBelowStrip(element: HTMLElement, block: ScrollLogicalPosition) {
  document.documentElement.style.scrollPaddingTop = `${$("sticky").offsetHeight + 8}px`;
  element.scrollIntoView({ block });
}

street.addEventListener("click", (event) => {
  const target = (event.target as Element).closest<HTMLElement>("button");
  if (!target) return;
  if (target.dataset.houma) {
    const houma = target.dataset.houma as Houma;
    open = open === houma ? null : houma;
    const { worst, down } = summary(houma);
    service = down[0] ?? worst?.service ?? "water";
    render();
    if (open) scrollBelowStrip(detail, "nearest");
  } else if (target.dataset.up && open) {
    addReport(open, service, target.dataset.up === "true");
    results = []; // the previous answer is not about this report
    render();
    flush();
  } else if (target.id === "close" && open) {
    const house = $(`house-${open}`);
    open = null;
    render();
    house.focus();
  }
});

street.addEventListener("change", (event) => {
  service = (event.target as HTMLInputElement).value as Service;
  render();
});

$("strip").addEventListener("click", (event) => {
  const houma = (event.target as Element).closest<HTMLElement>("[data-go]")?.dataset.go;
  if (houma) scrollBelowStrip($(`house-${houma}`), "start");
});

$("notice").addEventListener("click", (event) => {
  if (!(event.target as Element).closest("#dismiss")) return;
  results = [];
  render();
});

$("language").addEventListener("click", () => {
  language = language === "fr" ? "ar" : "fr";
  localStorage.setItem("language", language);
  t = strings[language];
  render();
});

render();
wakeUp();
navigator.serviceWorker?.register("/sw.js");
