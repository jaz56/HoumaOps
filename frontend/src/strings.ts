// Every text of the page. To correct the Arabic, edit only the second block.
import type { Houma, Service } from "./api";

const fr = {
  locale: "fr",
  dir: "ltr",
  otherLanguage: "تونسي",
  intro: "Le niveau d'eau, c'est le temps de coupure encore permis sur 30 jours.",
  demo: "Données de démonstration : certaines de ces coupures sont fictives.",
  houmas: {
    "la-marsa": "La Marsa",
    ariana: "Ariana",
    charguia: "Charguia",
    "le-bardo": "Le Bardo",
    "ben-arous": "Ben Arous",
    "el-menzah": "El Menzah",
  } as Record<Houma, string>,
  services: { water: "Eau", power: "Courant", internet: "Internet" } as Record<Service, string>,
  // The seventh tank. Two short lines for each state: they are written on the drawing.
  self: {
    unit: "de budget",
    label: "sur 1 heure",
    open: ["Déploiements", "ouverts"] as [string, string],
    blocked: ["Déploiements", "bloqués"] as [string, string],
    unknown: ["Mesure", "impossible"] as [string, string],
    about: "HoumaOps, notre propre application.",
    left: (percent: string) =>
      `Il reste ${percent} de notre budget d'erreur sur la dernière heure.`,
  },
  comma: ", ",
  strip: "Aller à une houma",
  minutes: "min",
  noData: "Pas de données",
  // Written on the tank, under the minutes.
  full: "Pleine",
  empty: (service: string) => `Vide : ${service}`,
  outage: "COUPURE",
  severalServices: (n: number) => `${n} services`,
  // Read aloud by screen readers instead of the drawing.
  tank: (houma: string, service: string, left: number) =>
    `${houma}. Service le plus touché : ${service}, il reste ${left} minutes sur 432.`,
  tankFull: (houma: string) => `${houma}. Aucune coupure en 30 jours, citerne pleine.`,
  tankBroken: "Objectif de 99 % manqué.",
  tankOutage: (services: string) => `Coupure en cours : ${services}.`,
  serviceDown: "Coupure en cours",
  serviceUp: "Ça marche",
  mttr: (time: string) => `Retour en ${time} en moyenne`,
  noMttr: "Aucune coupure terminée",
  lastIncidents: "Dernières coupures",
  noIncident: "Aucune coupure enregistrée.",
  ongoing: "en cours",
  chooseService: "Quel service ?",
  out: "C'est coupé",
  back: "C'est revenu",
  close: "Fermer",
  duration: (h: number, min: number) => (h ? `${h} h ${min} min` : `${min} min`),
  stale: (age: string) => `Pas de connexion au serveur. Données d'il y a ${age}.`,
  neverLoaded: "Pas de connexion au serveur. Tu peux quand même signaler une coupure.",
  pending: (n: number) =>
    n === 1
      ? "1 signalement gardé sur ce téléphone. Il partira au retour du réseau."
      : `${n} signalements gardés sur ce téléphone. Ils partiront au retour du réseau.`,
  sent: (what: string) =>
    `Signalement envoyé (${what}). Il compte quand plusieurs voisins confirment.`,
  refused: (what: string) =>
    `Signalement refusé (${what}). Il a plus de 24 h, ou l'heure du téléphone est fausse.`,
  trace: "Numéro de trace :",
};

const ar: typeof fr = {
  locale: "ar-TN-u-nu-latn",
  dir: "rtl",
  otherLanguage: "Français",
  intro: "قد ما فمّا ماء في الخزّان، قد ما مازال وقت مسموح للقصّان في 30 يوم.",
  demo: "معطيات للتجربة: فمّا قصّات هوني موش حقيقيّة.",
  houmas: {
    "la-marsa": "المرسى",
    ariana: "أريانة",
    charguia: "الشرقيّة",
    "le-bardo": "باردو",
    "ben-arous": "بن عروس",
    "el-menzah": "المنزه",
  },
  services: { water: "الماء", power: "الضو", internet: "الأنترنات" },
  self: {
    unit: "من الميزانيّة",
    label: "في ساعة",
    open: ["التحديثات", "مسموحة"],
    blocked: ["التحديثات", "موقّفة"],
    unknown: ["القيس", "موش ممكن"],
    about: "HoumaOps، التطبيقة متاعنا.",
    left: (percent) => `مازال ${percent} من ميزانيّة الأخطاء متاعنا في آخر ساعة.`,
  },
  comma: "، ",
  strip: "امشي لحومة",
  minutes: "دقيقة",
  noData: "ما فمّاش معطيات",
  full: "معبّي",
  empty: (service) => `فارغ: ${service}`,
  outage: "مقصوص",
  severalServices: (n) => `${n} خدمات`,
  tank: (houma, service, left) =>
    `${houma}. أكثر خدمة متضرّرة: ${service}، مازال ${left} دقيقة من 432.`,
  tankFull: (houma) => `${houma}. حتّى قصّة في 30 يوم، الخزّان معبّي.`,
  tankBroken: "هدف 99 % ما تحقّقش.",
  tankOutage: (services) => `مقصوص توّا: ${services}.`,
  serviceDown: "مقصوص توّا",
  serviceUp: "يخدم",
  mttr: (time) => `يرجع في ${time} في المعدّل`,
  noMttr: "حتّى قصّة ما وفات",
  lastIncidents: "آخر القصّات",
  noIncident: "ما فمّا حتّى قصّة مسجّلة.",
  ongoing: "مازال",
  chooseService: "أنا خدمة؟",
  out: "تقصّ",
  back: "رجع",
  close: "سكّر",
  duration: (h, min) => (h ? `${h} س ${min} دق` : `${min} دق`),
  stale: (age) => `ما فمّاش اتّصال بالسرفر. المعطيات عمرها ${age}.`,
  neverLoaded: "ما فمّاش اتّصال بالسرفر. تنجّم تبلّغ على قصّة بالرغم من هذا.",
  pending: (n) => `بلاغات محفوظة في التليفون: ${n}. تتبعث كي ترجع الكونكسيون.`,
  sent: (what) => `البلاغ تبعث (${what}). يتحسب كي يأكّدوه برشا جيران.`,
  refused: (what) => `البلاغ ترفض (${what}). فات عليه 24 ساعة، ولّا وقت التليفون غالط.`,
  trace: "رقم التتبّع:",
};

export const strings = { fr, ar };
export type Language = keyof typeof strings;
export type Strings = typeof fr;
