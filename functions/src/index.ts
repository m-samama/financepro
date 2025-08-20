/**
 * Import function triggers from their respective submodules:
 *
 * import {onCall} from "firebase-functions/v2/https";
 * import {onDocumentWritten} from "firebase-functions/v2/firestore";
 *
 * See a full list of supported triggers at https://firebase.google.com/docs/functions
 */

// import {onRequest} from "firebase-functions/https";
import {setGlobalOptions} from "firebase-functions";
import {onCall} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
// Use global fetch (Node 18+)
import {GoogleAuth} from "google-auth-library";
import * as logger from "firebase-functions/logger";

// Start writing functions
// https://firebase.google.com/docs/functions/typescript

// For cost control, you can set the maximum number of containers that can be
// running at the same time. This helps mitigate the impact of unexpected
// traffic spikes by instead downgrading performance. This limit is a
// per-function limit. You can override the limit for each function using the
// `maxInstances` option in the function's options, e.g.
// `onRequest({ maxInstances: 5 }, (req, res) => { ... })`.
// NOTE: setGlobalOptions does not apply to functions using the v1 API. V1
// functions should each use functions.runWith({ maxInstances: 10 }) instead.
// In the v1 API, each function can only serve one request per container, so
// this will be the maximum concurrent request count.
setGlobalOptions({ maxInstances: 10 });

if (!admin.apps.length) {
  admin.initializeApp();
}

export const iapVerify = onCall(async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    return {success: false, message: "unauthenticated"};
  }

  const {receipt, platform, productId} = request.data as {receipt: string; platform: "ios" | "android"; productId: string};
  try {
    let verified = false;
    if (platform === "ios") {
      verified = await verifyApple(receipt);
    } else {
      verified = await verifyGoogle(receipt);
    }
    if (!verified) {
      return {success: false, message: "verification failed"};
    }
    await admin.firestore().collection("users").doc(uid).set({
      entitlements: {
        premium: true,
        premiumMeta: {
          productId,
          platform,
          verifiedAt: admin.firestore.FieldValue.serverTimestamp(),
        },
      },
    }, {merge: true});
    return {success: true, message: "entitlement granted"};
  } catch (e:any) {
    logger.error("iapVerify error", e);
    return {success: false, message: String(e?.message ?? "unknown")};
  }
});

// Apple verification (App Store): expects app to pass appStoreReceipt string.
async function verifyApple(appStoreReceipt: string): Promise<boolean> {
  // Use App Store Server API or legacy verifyReceipt. Here we use legacy sandbox/production switch.
  const body = {
    "receipt-data": appStoreReceipt,
    // Recommended: include shared secret if using auto-renewable subscriptions.
  } as any;
  const endpoints = [
    "https://buy.itunes.apple.com/verifyReceipt",
    "https://sandbox.itunes.apple.com/verifyReceipt",
  ];
  for (const url of endpoints) {
    const res = await fetch(url, {method: "POST", body: JSON.stringify(body), headers: {"Content-Type": "application/json"}} as any);
    if (!res.ok) continue;
    const json = await res.json() as any;
    if (json.status === 0) {
      // Optionally validate bundle_id/product_id in receipt fields
      return true;
    }
  }
  return false;
}

// Google verification (Play Developer API) using service account
async function verifyGoogle(purchaseToken: string): Promise<boolean> {
  // For non-consumable in-app products: purchases.products:get
  // Set env: GOOGLE_APPLICATION_CREDENTIALS to service account json
  const auth = new GoogleAuth({scopes: ["https://www.googleapis.com/auth/androidpublisher"]});
  const client = await auth.getClient();
  const accessToken = await client.getAccessToken();
  const packageName = process.env.GOOGLE_PLAY_PACKAGE || "com.financetracker_pro";
  const sku = process.env.GOOGLE_PLAY_SKU || "premium_unlock";
  const url = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${packageName}/purchases/products/${sku}/tokens/${purchaseToken}`;
  const res = await fetch(url, {headers: {Authorization: `Bearer ${accessToken.token}`}} as any);
  if (!res.ok) return false;
  const json = await res.json() as any;
  // Verify purchaseState == 0 (purchased)
  return json.purchaseState === 0;
}

// export const helloWorld = onRequest((request, response) => {
//   logger.info("Hello logs!", {structuredData: true});
//   response.send("Hello from Firebase!");
// });
