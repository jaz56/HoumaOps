// The drawing of one house, as SVG text. Six houses, one function: only LOOKS changes.
import type { Houma } from "./api";

type Look = { top: number; roof: "dish" | "dome" | "chimney" | "sheds"; door: number };

// top: height of the roof line (smaller = taller house). door: its position on the wall.
const LOOKS: Record<Houma, Look> = {
  "la-marsa": { top: 158, roof: "dome", door: 30 },
  ariana: { top: 142, roof: "dish", door: 130 },
  charguia: { top: 166, roof: "sheds", door: 84 },
  "le-bardo": { top: 146, roof: "dome", door: 130 },
  "ben-arous": { top: 160, roof: "chimney", door: 30 },
  "el-menzah": { top: 136, roof: "dish", door: 84 },
};

// Small shapes on the free left side of the roof. (0,0) is on the roof line.
const ROOFS: Record<Look["roof"], string> = {
  dome: `<path class="wall" d="M12 0a20 20 0 0 1 40 0z"/><path class="line" d="M32-20v-9"/>`,
  dish: `<path class="line" d="M32 0v-20"/><path class="wall" d="M18-38a19 19 0 0 0 28 24z"/>`,
  chimney: `<path class="wall" d="M20 0v-62h20V0z"/><path class="stripe" d="M20-52h20v10H20z"/>`,
  sheds: `<path class="wall" d="M10 0v-24l21 14v-14l21 14V0z"/>`,
};

type Tank = {
  level: number | null; // 0 to 1, null when we have no data
  minutes: string; // the big number
  unit: string;
  label: string; // the worst service, or "empty"
};
export type Drawing = Tank & {
  name: string;
  outage: { title: string; service: string } | null;
};

// The tank on a roof. x: its left side. top: the height of the roof line.
function bigTank(id: string, x: number, top: number, d: Tank) {
  const y = top - 122;
  const water = 112 * (d.level ?? 0);
  const shape = `x="${x}" y="${y}" width="128" height="112" rx="14"`;
  return `<path class="line" d="M${x + 18} ${top}v-14M${x + 110} ${top}v-14"/>
    <path class="lid" d="M${x + 46} ${y - 4}h36"/>
    <clipPath id="clip-${id}"><rect ${shape}/></clipPath>
    <rect class="tank" ${shape}/>
    <rect class="water" clip-path="url(#clip-${id})" x="${x}" width="128"
      y="${y + 112 - water}" height="${water}"/>
    <rect class="tank-edge" ${shape}/>
    <text class="minutes" x="${x + 64}" y="${y + 48}">${d.minutes}</text>
    <text class="unit" x="${x + 64}" y="${y + 70}">${d.unit}</text>
    <text class="unit" x="${x + 64}" y="${y + 95}">${d.label}</text>`;
}

export function house(houma: Houma, d: Drawing) {
  const { top, roof, door } = LOOKS[houma];
  // From a hole in the tank, over the roof edge, down to the ground.
  const jet = `M62 ${top - 34}Q24 ${top - 40} 22 ${top + 10}V296`;

  const windows = [30, 84, 138]
    .filter((x) => Math.abs(x - door) > 20)
    .map(
      (x) =>
        `<path class="shutter" d="M${x} ${top + 58}h15v32h-15zM${x + 17} ${top + 58}h15v32h-15z"/>`,
    )
    .join("");
  const front = d.outage
    ? `<rect class="sign" x="38" y="${top + 48}" width="146" height="76" rx="4"/>
       <text class="sign-title" x="111" y="${top + 83}">${d.outage.title}</text>
       <text class="sign-service" x="111" y="${top + 112}">${d.outage.service}</text>
       <path class="jet" d="${jet}"/><path class="drops" d="${jet}"/>
       <ellipse class="puddle" cx="40" cy="295" rx="40" ry="5"/>`
    : `${windows}<path class="shutter" d="M${door} 300v-52a17 17 0 0 1 34 0v52z"/>`;

  return `<svg viewBox="0 0 200 300" preserveAspectRatio="xMidYMax" aria-hidden="true"
      class="${d.outage ? "leaking" : ""}">
    <g transform="translate(0 ${top})">${ROOFS[roof]}</g>
    ${bigTank(houma, 60, top, d)}
    <path class="wall front" d="M6 ${top}h188v300H6z"/>
    <path class="line" d="M2 ${top}h196"/>
    <text class="name" x="${d.outage ? 111 : 100}" y="${top + 36}">${d.name}</text>
    ${front}
  </svg>`;
}

// HoumaOps itself: a computer cabinet, not a house. Its lights are red when the gate refuses.
export function cabinet(d: Tank & { state: [string, string] }) {
  return `<svg viewBox="0 0 200 300" preserveAspectRatio="xMidYMax" aria-hidden="true"
      class="cabinet ${d.level ? "" : "blocked"}">
    ${bigTank("self", 36, 128, d)}
    <rect class="case" x="14" y="128" width="172" height="180" rx="6"/>
    <text class="name" x="100" y="160">HoumaOps</text>
    <text class="unit" x="100" y="185">${d.state[0]}</text>
    <rect class="unit-box" x="26" y="196" width="148" height="26" rx="3"/>
    <path class="vents" d="M38 209h84"/>
    <circle class="light" cx="142" cy="209" r="6"/><circle class="light" cx="160" cy="209" r="6"/>
    <rect class="sign" x="26" y="230" width="148" height="60" rx="4"/>
    <text class="sign-service" x="100" y="269">${d.state[1]}</text>
  </svg>`;
}

// The same tank without the house, for the strip and for the three services.
export const miniTank = (level: number | null) => {
  const water = 32 * (level ?? 0);
  return `<svg viewBox="0 0 40 40" class="mini" aria-hidden="true">
    <rect class="tank" x="4" y="4" width="32" height="32"/>
    <rect class="water" x="4" y="${36 - water}" width="32" height="${water}"/>
    <rect class="tank-edge" x="4" y="4" width="32" height="32" rx="5"/></svg>`;
};
