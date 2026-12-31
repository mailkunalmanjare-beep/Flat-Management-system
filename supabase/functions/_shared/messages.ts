// P1-NOT-07: the texts of the SMS / WhatsApp messages to tenants, in the three languages. Dates and "Rs" stay the same in all.
import { db, type Sql } from "./db.ts";

export const LANGS = "en|hi|mr";
export type Lang = "en" | "hi" | "mr";
type Bill = { org: string; amount: string; flat: string; no: string | null };
type Texts = {
  voice: string;
  reminder: (b: Bill, day: number, due: string) => string;
  receipt: (org: string, amount: string, no: string | null, receipt: string | null, balance: string) => string;
  advance: (org: string, amount: string, receipt: string | null, kept: string) => string;
  payLink: (b: Bill, url: string) => string;
  invite: (name: string, flat: string, url: string, login: string) => string;
};
export const say: Record<Lang, Texts> = {
  en: {
    voice: "Voice message. Open the app to listen.",
    reminder: (b, day, due) =>
      `${b.org}: ${b.amount} for flat ${b.flat} (${b.no}) ${day < 0 ? "is due on " + due : day === 0 ? "is due today" : "was due on " + due}. Please pay to avoid a late fee.`,
    receipt: (org, amount, no, receipt, balance) => `${org}: received ${amount} for ${no}. Receipt ${receipt}. Balance ${balance}.`,
    advance: (org, amount, receipt, kept) => `${org}: received ${amount}. Receipt ${receipt}. Advance rent kept for your next bills: ${kept}.`,
    payLink: (b, url) => `${b.org}: pay ${b.amount} for flat ${b.flat} (${b.no}) here: ${url}`,
    invite: (name, flat, url, login) =>
      `Hello ${name}, you are invited to the resident app for flat ${flat}: ${url} Login ID: ${login}. Ask the person who invited you for the password.`,
  },
  hi: {
    voice: "आवाज़ में संदेश है। सुनने के लिए ऐप खोलें।",
    reminder: (b, day, due) =>
      `${b.org}: फ्लैट ${b.flat} का बिल ${b.amount} (${b.no}) ${day < 0 ? due + " तक भरना है" : day === 0 ? "आज भरना है" : due + " को भरना था"}। लेट फीस से बचने के लिए कृपया भुगतान करें।`,
    receipt: (org, amount, no, receipt, balance) => `${org}: बिल ${no} के ${amount} मिल गए। रसीद ${receipt}। बाकी ${balance}।`,
    advance: (org, amount, receipt, kept) => `${org}: ${amount} मिल गए। रसीद ${receipt}। अगले बिलों के लिए एडवांस किराया जमा: ${kept}।`,
    payLink: (b, url) => `${b.org}: फ्लैट ${b.flat} का बिल ${b.amount} (${b.no}) यहाँ भरें: ${url}`,
    invite: (name, flat, url, login) => `नमस्ते ${name}, फ्लैट ${flat} के लिए आपका ऐप तैयार है: ${url} लॉगिन ID: ${login}। पासवर्ड उनसे लें जिन्होंने आपको जोड़ा है।`,
  },
  mr: {
    voice: "आवाजातील संदेश आहे. ऐकण्यासाठी ॲप उघडा.",
    reminder: (b, day, due) =>
      `${b.org}: फ्लॅट ${b.flat} चे बिल ${b.amount} (${b.no}) ${day < 0 ? due + " पर्यंत भरायचे आहे" : day === 0 ? "आज भरायचे आहे" : due + " ला भरायचे होते"}. उशिराचा दंड टाळण्यासाठी कृपया पैसे भरा.`,
    receipt: (org, amount, no, receipt, balance) => `${org}: बिल ${no} चे ${amount} मिळाले. पावती ${receipt}. बाकी ${balance}.`,
    advance: (org, amount, receipt, kept) => `${org}: ${amount} मिळाले. पावती ${receipt}. पुढच्या बिलांसाठी ॲडव्हान्स भाडे जमा: ${kept}.`,
    payLink: (b, url) => `${b.org}: फ्लॅट ${b.flat} चे बिल ${b.amount} (${b.no}) येथे भरा: ${url}`,
    invite: (name, flat, url, login) => `नमस्कार ${name}, फ्लॅट ${flat} साठी तुमचे ॲप तयार आहे: ${url} लॉगिन ID: ${login}. ज्यांनी तुम्हाला जोडले त्यांच्याकडून पासवर्ड घ्या.`,
  },
};
/** The texts in the tenant's own language, else the organization's. */
export async function speaks(orgId: string, occupantId: string | null, sql: Sql = db): Promise<Texts> {
  const [r] = await sql`select coalesce((select message_language from occupants where id = ${occupantId}::uuid and org_id = ${orgId}), message_language) as lang
    from org_settings where org_id = ${orgId}`;
  return say[(r?.lang ?? "en") as Lang];
}
