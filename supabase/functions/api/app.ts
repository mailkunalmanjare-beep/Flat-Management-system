// All app endpoints: the paths, JSON and error codes of the Spring API under /api/v1.
import { Hono } from "npm:hono@4.13.27";
import { accountRoutes } from "../_shared/account.ts";
import { agreementRoutes } from "../_shared/agreement.ts";
import { billingRoutes } from "../_shared/billing.ts";
import { fileRoutes } from "../_shared/files.ts";
import { caretakerRoutes } from "../_shared/caretaker.ts";
import { complaintRoutes } from "../_shared/complaint.ts";
import { createApp, type Env } from "../_shared/http.ts";
import { meterRoutes } from "../_shared/meter.ts";
import { noticeRoutes } from "../_shared/notice.ts";
import { occupantRoutes } from "../_shared/occupant.ts";
import { registerRoutes } from "../_shared/register.ts";
import { speechRoutes } from "../_shared/speech.ts";
import { opsRoutes } from "../_shared/ops.ts";
import { paymentRoutes } from "../_shared/payment.ts";
import { platformRoutes } from "../_shared/platform.ts";
import { policeRoutes } from "../_shared/police.ts";
import { proofRoutes } from "../_shared/proof.ts";
import { propertyRoutes } from "../_shared/property.ts";
import { razorpayRoutes } from "../_shared/razorpay.ts";
import { reportRoutes } from "../_shared/report.ts";
import { roomRoutes } from "../_shared/room.ts";
import { residentRoutes } from "../_shared/resident.ts";

export const app = createApp(/^\/api\/(health|v1\/(flats\/import-template|(resident|caretaker)\/login))$/);
app.get("/api/health", (c) => c.json({ status: "UP" }));
const v1 = new Hono<Env>();
const modules = [accountRoutes, fileRoutes, platformRoutes, propertyRoutes, occupantRoutes, billingRoutes, paymentRoutes, noticeRoutes, razorpayRoutes,
  proofRoutes, complaintRoutes, reportRoutes, residentRoutes, policeRoutes, agreementRoutes, meterRoutes, registerRoutes, speechRoutes, opsRoutes, caretakerRoutes, roomRoutes];
for (const add of modules) add(v1);
app.route("/api/v1", v1);
