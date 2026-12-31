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

export type Drawing = {
  name: string;
  level: number | null; // 0 to 1, null when we have no data
  minutes: string;
  unit: string;
  label: string; // the worst service, or "empty"
  outage: { title: string; service: string } | null;
};

export function house(houma: Houma, d: Drawing) {
  const { top, roof, door } = LOOKS[houma];
  const tank = { x: 60, y: top - 122, width: 128, height: 112 };
  const water = tank.height * (d.level ?? 0);
  const shape = `x="${tank.x}" y="${tank.y}" width="${tank.width}" height="${tank.height}" rx="14"`;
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
    <path class="line" d="M78 ${top}v-14M170 ${top}v-14"/>
    <path class="lid" d="M106 ${tank.y - 4}h36"/>
    <clipPath id="clip-${houma}"><rect ${shape}/></clipPath>
    <rect class="tank" ${shape}/>
    <rect class="water" clip-path="url(#clip-${houma})" x="${tank.x}" width="${tank.width}"
      y="${tank.y + tank.height - water}" height="${water}"/>
    <rect class="tank-edge" ${shape}/>
    <text class="minutes" x="124" y="${tank.y + 48}">${d.minutes}</text>
    <text class="unit" x="124" y="${tank.y + 70}">${d.unit}</text>
    <text class="unit" x="124" y="${tank.y + 95}">${d.label}</text>
    <path class="wall front" d="M6 ${top}h188v300H6z"/>
    <path class="line" d="M2 ${top}h196"/>
    <text class="name" x="${d.outage ? 111 : 100}" y="${top + 36}">${d.name}</text>
    ${front}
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
