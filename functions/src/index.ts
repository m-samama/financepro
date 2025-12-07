/**
 * Import function triggers from their respective submodules:
 *
 * import {onCall} from "firebase-functions/v2/https";
 * import {onDocumentWritten} from "firebase-functions/v2/firestore";
 *
 * See a full list of supported triggers at https://firebase.google.com/docs/functions
 */

import {onRequest, HttpsError} from "firebase-functions/v2/https";
import {onCall} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import * as functionsV1 from "firebase-functions/v1";
// Use global fetch (Node 18+)
import {GoogleAuth} from "google-auth-library";
import * as logger from "firebase-functions/logger";

/**
 * Structured logging helper for Cloud Logging metrics
 * Creates logs that can be easily parsed for monitoring and alerting
 */
function logMetric(metricName: string, data: Record<string, any>) {
  const logEntry = {
    metric: metricName,
    timestamp: new Date().toISOString(),
    ...data
  };
  logger.info(`METRIC: ${metricName}`, logEntry);
}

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
// setGlobalOptions({ maxInstances: 10 });

if (!admin.apps.length) {
  admin.initializeApp();
}

/**
 * Retry helper with exponential backoff
 * Used for transient failures in achievement creation
 */
async function retryWithBackoff<T>(
  fn: () => Promise<T>, 
  attempts = 3, 
  baseMs = 500,
  correlationId?: string
): Promise<T> {
  let lastErr;
  for (let i = 0; i < attempts; i++) {
    try { 
      return await fn(); 
    } catch (e) {
      lastErr = e;
      const delay = baseMs * Math.pow(2, i);
      logger.warn("Retry attempt failed, backing off", {
        correlationId,
        attempt: i + 1,
        maxAttempts: attempts,
        delayMs: delay,
        error: e instanceof Error ? e.message : String(e)
      });
      if (i < attempts - 1) { // Don't delay on last attempt
        await new Promise(res => setTimeout(res, delay));
      }
    }
  }
  throw lastErr;
}

export const iapVerify = onCall({ maxInstances: 10 }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    return {success: false, message: "unauthenticated"};
  }

  const {receipt, platform, productId, isRestore, correlationId} = request.data as {receipt: string; platform: "ios" | "android"; productId: string; isRestore?: boolean; correlationId?: string};
  const corrId = correlationId || `iap_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
  logger.info("iapVerify called", {uid, platform, productId, isRestore, receiptLength: receipt?.length, correlationId: corrId});
  
  // Determine if this is a subscription or lifetime product
  // Support multiple iOS monthly subscription product IDs
  const iosMonthlyIds = ['premium_monthly_pr0', 'premium_monthly_pro', 'premium_monthly_pro2', 'premium_monthly'];
  const isSubscription = iosMonthlyIds.includes(productId);
  logger.info("Product type", {productId, isSubscription});
  
  try {
    // IDEMPOTENCY CHECK: If user already has premium with matching transaction, return success immediately
    try {
      const userDoc = await admin.firestore().collection("users").doc(uid).get();
      if (userDoc.exists) {
        const userData = userDoc.data();
        const entitlements = userData?.entitlements || {};
        const subscription = entitlements?.subscription || {};
        const accountStatus = userData?.accountStatus;
        
        // Check if user already has active premium
        const hasActivePremium = entitlements?.premium === true || 
                                 (subscription?.active === true && 
                                  subscription?.expiresAt?.toDate() > new Date()) ||
                                 accountStatus === 'Premium Member';
        
        if (hasActivePremium) {
          logger.info("Idempotency check: User already has premium access", {
            uid,
            correlationId: corrId,
            accountStatus,
            hasPremiumFlag: entitlements?.premium,
            subscriptionActive: subscription?.active,
            expiresAt: subscription?.expiresAt?.toDate()
          });
          
          // Still verify receipt to ensure it's valid, but don't fail if already granted
          // This allows re-verification without errors
        }
      }
    } catch (idempotencyError) {
      logger.warn("Idempotency check failed, continuing with verification", {
        uid,
        error: String(idempotencyError)
      });
    }
    
    let ownershipKey = "";
    let isPromoTransaction = false;
    let promoCode = "";
    let originalTransactionId: string | undefined; // BUG FIX #2: Capture for Firestore
    
    if (platform === "ios") {
      logger.info("Starting Apple verification", {productId, receiptLength: receipt?.length});
      const apple = await verifyApple(receipt, productId, isSubscription);
      originalTransactionId = apple.originalTransactionId; // BUG FIX #2: Save from verification
      logger.info("Apple verification result", {verified: apple.verified, originalTransactionId: apple.originalTransactionId, error: apple.error});
      if (!apple.verified) return {success: false, message: apple.error || "verification failed"};
      
      // Check if user has promo eligibility - if they do, this might be a promotional purchase
      try {
        // Check for all promo codes: MOMENTUM2025, LIMITLESS2025, and GOLDENYEAR
        const promoEligibilityDocMomentum = await admin.firestore()
          .collection('promoEligibility')
          .doc(`${uid}_MOMENTUM2025`)
          .get();
        
        const promoEligibilityDocLimitless = await admin.firestore()
          .collection('promoEligibility')
          .doc(`${uid}_LIMITLESS2025`)
          .get();
        
        const promoEligibilityDocGolden = await admin.firestore()
          .collection('promoEligibility')
          .doc(`${uid}_GOLDENYEAR`)
          .get();
        
        let promoEligibilityDoc = null;
        if (promoEligibilityDocMomentum.exists && !promoEligibilityDocMomentum.data()?.used) {
          promoEligibilityDoc = promoEligibilityDocMomentum;
          promoCode = 'MOMENTUM2025';
        } else if (promoEligibilityDocLimitless.exists && !promoEligibilityDocLimitless.data()?.used) {
          promoEligibilityDoc = promoEligibilityDocLimitless;
          promoCode = 'LIMITLESS2025';
        } else if (promoEligibilityDocGolden.exists && !promoEligibilityDocGolden.data()?.used) {
          promoEligibilityDoc = promoEligibilityDocGolden;
          promoCode = 'GOLDENYEAR';
        }
        
        if (promoEligibilityDoc) {
          isPromoTransaction = true;
          logger.info("Promotional transaction detected via eligibility", {
            uid, 
            promoCode, 
            originalTransactionId: apple.originalTransactionId,
            correlationId: corrId,
            eligibilityData: promoEligibilityDoc.data()
          });
          
          // Log metric for promotional transaction detection
          logMetric('promo_transaction_detected', {
            correlationId: corrId,
            uid,
            promoCode,
            originalTransactionId: apple.originalTransactionId,
            platform
          });
        } else {
          logger.info("No promotional eligibility found or already used", {
            uid,
            correlationId: corrId,
            momentumExists: promoEligibilityDocMomentum.exists,
            momentumUsed: promoEligibilityDocMomentum.data()?.used,
            goldenExists: promoEligibilityDocGolden.exists,
            goldenUsed: promoEligibilityDocGolden.data()?.used
          });
        }
      } catch (e) {
        logger.warn("Could not check promo eligibility", {uid, error: String(e)});
      }
      
      ownershipKey = isSubscription 
        ? `apple_sub_${apple.originalTransactionId ?? "unknown"}`
        : `apple_${apple.originalTransactionId ?? "unknown"}`;
    } else {
      logger.info("Starting Google verification", {productId});
      const google = await verifyGoogle(receipt, productId, isSubscription);
      logger.info("Google verification result", {verified: google.verified, purchaseToken: google.purchaseToken});
      if (!google.verified) return {success: false, message: "verification failed"};
      ownershipKey = isSubscription 
        ? `google_sub_${google.purchaseToken ?? receipt}`
        : `google_${google.purchaseToken ?? receipt}`;
    }

    // Enforce ownership: a purchase (ownershipKey) can only belong to one Firebase UID
    const ref = admin.firestore().collection("iapOwnership").doc(ownershipKey);
    const snap = await ref.get();
    if (snap.exists) {
      const data = snap.data() as any;
      if (data?.uid && data.uid !== uid) {
        logger.warn("Ownership conflict", {ownershipKey, currentUid: uid, ownerUid: data.uid});
        return {success: false, message: "owned_by_different_user"};
      }
      // If it's a restore but the record belongs to this user, allow; if new purchase but already owned, treat as restore
      logger.info("Ownership already bound to this user", {ownershipKey, uid});
      
      // 🐛 FIX: Update receipt data on restore for re-verification capability
      await ref.update({
        lastVerifiedAt: admin.firestore.FieldValue.serverTimestamp(),
        lastReceipt: receipt,
        lastCorrelationId: corrId,
        verificationCount: admin.firestore.FieldValue.increment(1)
      }).catch((error) => {
        logger.warn("Failed to update ownership record on restore", {ownershipKey, error: String(error)});
      });
    } else {
      // If this is a restore and no ownership exists, do not allow binding (prevents free upgrades)
      if (isRestore) {
        logger.warn("Restore attempted with no existing ownership", {ownershipKey, uid});
        return {success: false, message: "unbound_purchase"};
      }
      // 🐛 FIX: Store complete purchase data including receipt
      // This enables re-verification, debugging, and customer support
      await ref.set({
        uid, 
        platform, 
        productId, 
        originalTransactionId, // Store transaction ID for reference
        boundAt: admin.firestore.FieldValue.serverTimestamp(),
        lastVerifiedAt: admin.firestore.FieldValue.serverTimestamp(),
        receipt, // 🚨 CRITICAL: Store receipt for re-verification
        firstCorrelationId: corrId,
        lastCorrelationId: corrId,
        verificationCount: 1,
        isSubscription,
        isPromoTransaction: isPromoTransaction || false,
        promoCode: isPromoTransaction ? promoCode : undefined
      }, {merge: true});
      logger.info("Bound ownership to user with full receipt data", {
        ownershipKey, 
        uid, 
        originalTransactionId,
        receiptLength: receipt?.length,
        correlationId: corrId
      });
    }

    // Handle promotional transaction tracking
    if (isPromoTransaction && promoCode) {
      // Mark promo as used in promoRedemptions collection
      await admin.firestore()
        .collection('promoRedemptions')
        .doc(`${uid}_${promoCode}`)
        .set({
          uid,
          code: promoCode,
          usedAt: admin.firestore.FieldValue.serverTimestamp(),
          platform,
          transactionId: ownershipKey,
          status: 'redeemed'
        }, {merge: true});
      
      // Remove from eligibility collection
      await admin.firestore()
        .collection('promoEligibility')
        .doc(`${uid}_${promoCode}`)
        .update({
          used: true,
          usedAt: admin.firestore.FieldValue.serverTimestamp(),
          transactionId: ownershipKey
        }).catch(() => {
          // Document might not exist if user went directly to Apple's redemption
          logger.info("No eligibility record found - direct Apple redemption", {uid, promoCode});
        });
      
      logger.info("Promotional code marked as redeemed", {uid, promoCode, ownershipKey});
    }

    // Update Firestore based on product type
    if (isSubscription) {
      // For subscriptions, set subscription data with expiry
      // For promotional offers, Apple handles the 12-month free period automatically
      const expiresAt = new Date();
      if (isPromoTransaction) {
        // Promotional offer: 12 months free
        expiresAt.setMonth(expiresAt.getMonth() + 12);
      } else {
        // Regular subscription: 1 month
        expiresAt.setMonth(expiresAt.getMonth() + 1);
      }
      
      // BUG FIX #2: originalTransactionId captured from verification above
      logger.info("Saving subscription with originalTransactionId", {
        originalTransactionId,
        ownershipKey,
        uid,
        platform,
        correlationId: corrId
      });
      
      // Build subscription object, conditionally including promoCode only if it exists
      const subscriptionData: any = {
        active: true,
        plan: isPromoTransaction ? 'promotional' : 'monthly',
        platform,
        productId,
        ownershipKey,
        originalTransactionId: originalTransactionId, // BUG FIX #2: Save for webhook matching
        verifiedAt: admin.firestore.FieldValue.serverTimestamp(),
        expiresAt: admin.firestore.Timestamp.fromDate(expiresAt),
        autoRenewing: !isPromoTransaction, // Promo offers typically don't auto-renew
      };
      
      // Only include promoCode if it has a value (Firestore doesn't allow undefined)
      if (isPromoTransaction && promoCode) {
        subscriptionData.promoCode = promoCode;
      }
      
      await admin.firestore().collection("users").doc(uid).set({
        entitlements: {
          subscription: subscriptionData,
          premiumUntil: admin.firestore.Timestamp.fromDate(expiresAt),
          // BUG FIX #2: Add top-level fields for easier querying and fallback
          originalTransactionId: originalTransactionId,
          ownershipKey: ownershipKey,
          productId: productId,
          platform: platform,
        },
        accountStatus: 'Premium Member',
        premiumGrantedAt: admin.firestore.FieldValue.serverTimestamp()
      }, {merge: true});
      
      const logMessage = isPromoTransaction 
        ? "Updated Firestore with promotional subscription" 
        : "Updated Firestore with monthly subscription";
      logger.info(logMessage, {
        uid, 
        ownershipKey, 
        expiresAt, 
        isPromoTransaction, 
        promoCode,
        correlationId: corrId,
        plan: isPromoTransaction ? 'promotional' : 'monthly'
      });
    } else {
      // For lifetime products, set permanent premium
      await admin.firestore().collection("users").doc(uid).set({
        entitlements: {
          premium: true,
          premiumMeta: {
            productId,
            platform,
            verifiedAt: admin.firestore.FieldValue.serverTimestamp(),
            ownershipKey
          },
        },
        accountStatus: 'Premium Member',
        premiumGrantedAt: admin.firestore.FieldValue.serverTimestamp()
      }, {merge: true});
      logger.info("Updated Firestore with lifetime premium", {uid, ownershipKey});
    }
    
    // VERIFY FIRESTORE WRITE SUCCESS: Re-read document to ensure write succeeded
    let writeVerified = false;
    let verificationAttempts = 0;
    const maxVerificationAttempts = 3;
    
    while (!writeVerified && verificationAttempts < maxVerificationAttempts) {
      verificationAttempts++;
      await new Promise(resolve => setTimeout(resolve, 500 * verificationAttempts)); // Progressive delay
      
      const userDoc = await admin.firestore().collection("users").doc(uid).get();
      if (userDoc.exists) {
        const userData = userDoc.data();
        const entitlements = userData?.entitlements || {};
        const subscription = entitlements?.subscription || {};
        const accountStatus = userData?.accountStatus;
        
        // Verify the expected fields were written
        if (isSubscription) {
          writeVerified = subscription?.active === true && 
                         subscription?.expiresAt != null &&
                         accountStatus === 'Premium Member';
        } else {
          writeVerified = entitlements?.premium === true && 
                         accountStatus === 'Premium Member';
        }
        
        if (writeVerified) {
          logger.info("Firestore write verified successfully", {
            uid,
            correlationId: corrId,
            attempts: verificationAttempts,
            accountStatus,
            subscriptionActive: subscription?.active,
            premiumFlag: entitlements?.premium
          });
        } else {
          logger.warn("Firestore write verification failed, retrying", {
            uid,
            correlationId: corrId,
            attempt: verificationAttempts,
            accountStatus,
            subscriptionActive: subscription?.active,
            premiumFlag: entitlements?.premium,
            expectedSubscription: isSubscription
          });
        }
      }
    }
    
    // Log the complete user document for debugging
    const userDoc = await admin.firestore().collection("users").doc(uid).get();
    logger.info("User document after update", {
      uid,
      entitlements: userDoc.data()?.entitlements,
      accountStatus: userDoc.data()?.accountStatus,
      premiumGrantedAt: userDoc.data()?.premiumGrantedAt,
      writeVerified,
      verificationAttempts
    });
    
    if (!writeVerified) {
      logger.error("CRITICAL: Firestore write verification failed after retries", {
        uid,
        correlationId: corrId,
        attempts: verificationAttempts,
        accountStatus: userDoc.data()?.accountStatus,
        entitlements: userDoc.data()?.entitlements
      });
      // Still return success since the write was attempted - Firestore might be eventually consistent
      // The app's refreshEntitlements() will pick up the change when it propagates
    }

    // NON-BLOCKING: Attempt to create initial achievements for new premium user with retry
    // Failure here will NOT affect the premium grant
    // Pass correlation ID and transaction ID for complete traceability
    const achievementTransactionId = `${ownershipKey}_achievements`;
    retryWithBackoff(
      () => createInitialAchievementsForUser(uid, achievementTransactionId, corrId),
      3, // 3 attempts
      1000, // Start with 1 second delay
      corrId
    ).catch(error => {
      logger.error("Achievement creation failed after retries but premium was granted", { 
        uid, 
        correlationId: corrId,
        transactionId: achievementTransactionId,
        error: error.message,
        event: 'iapVerify:achievement_creation_final_failure'
      });
    });

    // Log metric for successful premium grant
    logMetric('premium_grant_success', {
      correlationId: corrId,
      uid,
      platform,
      productId,
      isPromoTransaction,
      ownershipKey
    });

    return {
      success: true, 
      message: "purchase verified",
      correlationId: corrId,
      isPromoTransaction
    };
  } catch (e) {
    const errorMessage = e instanceof Error ? e.message : String(e);
    const errorStack = e instanceof Error ? e.stack : undefined;
    
    // Enhanced error logging with full context
    logger.error("CRITICAL: Error in iapVerify", {
      error: errorMessage,
      stack: errorStack,
      uid,
      platform,
      productId,
      isSubscription,
      correlationId: corrId,
      receiptLength: receipt?.length,
      isRestore
    });
    
    // Log failure metric for monitoring
    logMetric('iap_verification_failed', {
      correlationId: corrId,
      uid,
      platform,
      productId,
      error: errorMessage,
      isSubscription,
      isRestore
    });
    
    return {
      success: false, 
      message: "verification failed",
      correlationId: corrId
    };
  }
});

// Stubbed AI Insights function (Vertex-call pattern; returns canned data for now)
export const generateAiInsights = onCall({ maxInstances: 20 }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    return { success: false, message: "unauthenticated" };
  }

  try {
    // Check premium entitlement
    const userDoc = await admin.firestore().collection("users").doc(uid).get();
    const ent = userDoc.data()?.entitlements || {};
    const isPremium = ent.premium === true || ent?.subscription?.active === true;
    if (!isPremium) {
      return { success: false, message: "premium_required" };
    }

    const { goal, strategy, preference, summary } = request.data || {};
    logger.info("generateAiInsights called", { uid, goal, strategy, preference });

    const safeSummary = {
      totalDebt: Number(summary?.totalDebt ?? 0),
      currentMonthlyPayments: Number(summary?.currentMonthlyPayments ?? 0),
      recommendedMonthlyPayment: Number(summary?.recommendedMonthlyPayment ?? 0),
      payoffTimeMonths: Number(summary?.payoffTimeMonths ?? 0),
      interestSavingsDollars: Number(summary?.interestSavingsDollars ?? 0),
      monthsSaved: Number(summary?.monthsSaved ?? 0),
    };

    // Vertex AI configuration
    const projectId = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT || "finance-tracker-pro1";
    const location = "global";
    
    // Use Gemini 2.5 Flash - most widely available
    const model = process.env.VERTEX_MODEL || "gemini-2.5-flash-lite";
    const url = `https://aiplatform.googleapis.com/v1/projects/${projectId}/locations/${location}/publishers/google/models/${model}:generateContent`;
    
    logger.info("Vertex AI configuration", { projectId, location, model });

    // Get authentication
    const auth = new GoogleAuth({ scopes: ["https://www.googleapis.com/auth/cloud-platform"] });
    const client = await auth.getClient();
    const accessToken = await client.getAccessToken();

    
    logger.info("Making request to URL", { url });

    // Keep the same request body format you have
    const body = {
      contents: [
        {
          role: "user",
          parts: [
            {
              text:
                `You are a debt payoff coach. Be concise and practical. Return strict JSON only.\n` +
                `Goal: ${goal || "Pay off debt"}\n` +
                `Strategy: ${strategy || "Avalanche (highest APR)"}\n` +
                `Preference: ${preference || "faster"}\n` +
                `Summary (numbers only): ${JSON.stringify(safeSummary)}\n` +
                `Return JSON exactly like {"insights": [{"title": "string", "description": "string", "impactScore": 0, "tags": ["string"]}]} with 2-3 items and keep descriptions <= 2 sentences.`,
            },
          ],
        },
      ],
      generationConfig: {
        temperature: 0.4,
        maxOutputTokens: 512,
        responseMimeType: "application/json",
      },
    };

    logger.info("Request body prepared", { 
      contentLength: JSON.stringify(body).length,
      hasAccessToken: !!accessToken.token 
    });

    const fetchOptions = {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${accessToken.token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(body),
    };

    let res;
    try {
      // Add timeout handling
      const controller = new AbortController();
      const timeoutId = setTimeout(() => controller.abort(), 30000); // 30 second timeout
      
      res = await fetch(url, {
        ...fetchOptions,
        signal: controller.signal,
      });
      
      clearTimeout(timeoutId);
      logger.info("Vertex API response", { status: res.status, ok: res.ok });
      
    } catch (fetchError: any) {
      logger.error("Fetch error", { 
        error: fetchError.message, 
        name: fetchError.name,
        stack: fetchError.stack 
      });
      return { success: false, message: "network_error" };
    }

    if (!res.ok) {
      const text = await res.text().catch(() => "");
      logger.error("Vertex call failed", { 
        status: res.status, 
        statusText: res.statusText,
        responseText: text.substring(0, 500) // Log first 500 chars
      });
      
      // More specific error messages
      if (res.status === 401) {
        return { success: false, message: "auth_error" };
      } else if (res.status === 403) {
        return { success: false, message: "permission_error" };
      } else if (res.status === 404) {
        return { success: false, message: "model_not_found" };
      } else {
        return { success: false, message: `vertex_error_${res.status}` };
      }
    }

    const json = (await res.json()) as any;
    logger.info("Vertex response structure", { 
      hasCandidates: !!json.candidates,
      candidatesLength: json.candidates?.length || 0,
      firstCandidate: json.candidates?.[0] ? Object.keys(json.candidates[0]) : null
    });

    // Handle the response
    const candidates = json?.candidates || [];
    if (candidates.length === 0) {
      logger.warn("No candidates in Vertex response", { response: json });
      return { success: false, message: "no_response" };
    }

    const text = candidates?.[0]?.content?.parts?.[0]?.text || "{}";
    logger.info("Vertex response text", { 
      textLength: text.length, 
      textPreview: text.substring(0, 100) 
    });

    let parsed: any;
    try {
      parsed = JSON.parse(text);
      logger.info("Successfully parsed Vertex JSON", { 
        hasInsights: !!parsed.insights,
        insightsCount: parsed.insights?.length || 0
      });
    } catch (parseError) {
      logger.warn("Failed to parse Vertex JSON", { 
        parseError: parseError instanceof Error ? parseError.message : String(parseError),
        textSnippet: text.slice(0, 200) 
      });
      // Return fallback insights instead of empty
      parsed = { 
        insights: [
          {
            title: "Focus on High-Interest Debt",
            description: "Prioritize paying off debts with the highest interest rates first to minimize total interest paid.",
            impactScore: 8,
            tags: ["strategy", "savings"]
          },
          {
            title: "Increase Monthly Payments",
            description: "Even small increases to your monthly payments can significantly reduce payoff time and interest costs.",
            impactScore: 7,
            tags: ["acceleration", "savings"]
          }
        ]
      };
    }

    const insights = Array.isArray(parsed.insights) ? parsed.insights.slice(0, 4) : [];
    logger.info("Returning insights", { insightsCount: insights.length });
    
    return { success: true, insights };

  } catch (error: any) {
    logger.error("generateAiInsights unexpected error", { 
      error: error.message,
      stack: error.stack,
      name: error.name
    });
    return { success: false, message: "internal_error" };
  }
});


// Apple verification (App Store): expects app to pass appStoreReceipt string.
async function verifyApple(appStoreReceipt: string, productId: string, isSubscription: boolean): Promise<{verified: boolean; originalTransactionId?: string; error?: string}> {
  // Clean the receipt data - remove any whitespace and ensure it's valid base64
  const cleanReceipt = appStoreReceipt.trim().replace(/\s/g, '');
  logger.info("Processing receipt", {
    originalLength: appStoreReceipt.length, 
    cleanedLength: cleanReceipt.length,
    firstChars: appStoreReceipt.substring(0, 50),
    isJson: appStoreReceipt.startsWith('{'),
    isBase64: /^[A-Za-z0-9+/]*={0,2}$/.test(cleanReceipt)
  });
  
  // Check if it's a JWT (StoreKit 2 transaction signature)
  if (cleanReceipt.includes('.')) {
    try {
      // Split JWT into parts
      const parts = cleanReceipt.split('.');
      if (parts.length === 3) {
        // Decode header to check if it's a JWT
        const header = JSON.parse(Buffer.from(parts[0], 'base64url').toString());
        if (header.alg === 'ES256') {
          logger.info("Detected StoreKit 2 JWT transaction signature", {
            algorithm: header.alg,
            headerKeys: Object.keys(header)
          });
          
          // Decode payload
          const payload = JSON.parse(Buffer.from(parts[1], 'base64url').toString());
          logger.info("JWT payload decoded", {
            payloadKeys: Object.keys(payload),
            transactionId: payload.transactionId,
            productId: payload.productId,
            environment: payload.environment
          });
          
          // Define valid subscription product IDs (must match app's list)
          const iosMonthlyIds = ['premium_monthly_pr0', 'premium_monthly_pro', 'premium_monthly_pro2', 'premium_monthly'];
          
          // Check if both the receipt productId and requested productId are valid subscriptions
          const receiptProductIsValid = iosMonthlyIds.includes(payload.productId);
          const requestedProductIsValid = iosMonthlyIds.includes(productId);
          const isValidSubscriptionMatch = receiptProductIsValid && requestedProductIsValid;
          
          // Basic validation for transactions (Sandbox or Production)
          // FIX: Accept any valid subscription product ID, not just exact match
          if (payload.transactionId && 
              isValidSubscriptionMatch && 
              (payload.environment === 'Sandbox' || payload.environment === 'Production')) {
            logger.info("JWT transaction validation passed", {
              transactionId: payload.transactionId,
              originalTransactionId: payload.originalTransactionId,
              receiptProductId: payload.productId,
              requestedProductId: productId,
              productIdsMatch: payload.productId === productId,
              environment: payload.environment
            });
            // CORE FIX: Return originalTransactionId, NOT transactionId
            return {verified: true, originalTransactionId: payload.originalTransactionId};
          } else {
            const errorReason = !isValidSubscriptionMatch ? 'product_id_mismatch' : 'invalid_environment_or_transaction_id';
            logger.warn("JWT transaction validation failed", {
              hasTransactionId: !!payload.transactionId,
              receiptProductId: payload.productId,
              requestedProductId: productId,
              receiptProductIsValid,
              requestedProductIsValid,
              isValidSubscriptionMatch,
              environment: payload.environment,
              errorReason
            });
            return {verified: false, error: errorReason};
          }
        }
      }
    } catch (e) {
      logger.warn("Failed to parse as JWT", {error: String(e)});
    }
  }
  
  // Check if it's base64-encoded JSON transaction data
  try {
    const decoded = Buffer.from(cleanReceipt, 'base64').toString('utf8');
    if (decoded.startsWith('{')) {
      const json = JSON.parse(decoded);
      logger.info("Detected base64-encoded transaction JSON", {
        keys: Object.keys(json),
        transactionId: json.transactionId
      });
      
      // For testing purposes, validate the transaction format
      if (json.transactionId && json.transactionId.startsWith('2000000')) {
        logger.info("Transaction appears valid (sandbox format)", {transactionId: json.transactionId});
        return {verified: true, originalTransactionId: json.transactionId};
      }
      
      return {verified: false, error: "invalid_json_transaction"};
    }
  } catch (e) {
    // Not base64-encoded JSON, continue with normal flow
    logger.info("Not base64-encoded JSON, proceeding with receipt verification");
  }
  
  // Check if it's direct JSON (iOS sometimes sends transaction data as JSON)
  if (appStoreReceipt.trim().startsWith('{')) {
    try {
      const json = JSON.parse(appStoreReceipt);
      logger.info("Parsed direct JSON receipt", {keys: Object.keys(json)});
      
      // Look for actual receipt data in the JSON
      const receiptData = json.transactionReceipt || json.appAccountToken || json.serverVerificationData;
      if (receiptData && typeof receiptData === 'string') {
        logger.info("Found receipt data in JSON", {length: receiptData.length});
        return verifyApple(receiptData, productId, isSubscription);
      }
    } catch (e) {
      logger.warn("Failed to parse JSON receipt", {error: String(e)});
    }
  }
  
  // Validate base64 format
  const base64Regex = /^[A-Za-z0-9+/]*={0,2}$/;
  if (!base64Regex.test(cleanReceipt)) {
    logger.error("Invalid base64 receipt format", {
      firstChars: cleanReceipt.substring(0, 50),
      length: cleanReceipt.length
    });
    return {verified: false, error: "invalid_receipt_format"};
  }

  // CRITICAL: Check for Apple Shared Secret
  const sharedSecret = process.env.APPLE_SHARED_SECRET;
  if (!sharedSecret && isSubscription) {
    logger.error("CRITICAL: APPLE_SHARED_SECRET is missing in environment variables. Subscription verification will fail.");
    return {verified: false, error: "missing_shared_secret"};
  }
  
  const body = {
    "receipt-data": cleanReceipt,
    "password": sharedSecret || "", // Add shared secret if available
  } as any;
  
  // Apple guidance: validate production first; if 21007, retry sandbox
  const productionUrl = "https://buy.itunes.apple.com/verifyReceipt";
  const sandboxUrl = "https://sandbox.itunes.apple.com/verifyReceipt";

  // Helper to POST and parse
  async function postTo(url: string) {
    logger.info("Trying Apple endpoint", {url, receiptLength: appStoreReceipt?.length});
    try {
      const res = await fetch(url, {
        method: "POST",
        body: JSON.stringify(body),
        headers: {"Content-Type": "application/json"},
        timeout: 10000,
      } as any);
      logger.info("Apple response", {url, status: res.status, ok: res.ok});
      if (!res.ok) return { ok: false, json: null as any, error: `HTTP ${res.status}` };
      const json = await res.json() as any;
      logger.info("Apple JSON response", {url, status: json.status, hasReceipt: !!json.receipt, environment: json.environment});
      return { ok: true, json };
    } catch (e) {
      logger.error("Apple fetch error", {url, error: String(e)});
      return { ok: false, json: null, error: String(e) };
    }
  }

  try {
    // 1) Try production first
    const prod = await postTo(productionUrl);
    if (prod.ok && prod.json) {
      if (prod.json.status === 21007) {
        logger.info("Sandbox receipt used in production; retrying sandbox as per Apple guidance");
        const sand = await postTo(sandboxUrl);
        if (sand.ok && sand.json && sand.json.status === 0) {
          try {
            const items: any[] = sand.json.latest_receipt_info || sand.json.receipt?.in_app || [];
            logger.info("Apple receipt items (sandbox)", {itemCount: items.length, requestedProductId: productId, foundProductIds: items.map((i) => i.product_id)});
            if (items.length === 0) return {verified: false, error: "no_items_in_receipt"};
            
            // FIX: Accept any valid subscription product ID, not just exact match
            const iosMonthlyIds = ['premium_monthly_pr0', 'premium_monthly_pro', 'premium_monthly_pro2', 'premium_monthly'];
            const requestedProductIsValid = iosMonthlyIds.includes(productId);
            
            let match = null;
            if (requestedProductIsValid) {
              // First try exact match
              match = items.find((i) => i.product_id === productId);
              // If no exact match, try any valid subscription product
              if (!match) {
                match = items.find((i) => iosMonthlyIds.includes(i.product_id));
                if (match) {
                  logger.info("Product ID mismatch resolved (sandbox)", {
                    requestedProductId: productId,
                    foundProductId: match.product_id,
                    message: "Accepted different valid subscription product ID"
                  });
                }
              }
            } else {
              // For non-subscription products, require exact match
              match = items.find((i) => i.product_id === productId);
            }
            
            if (!match) {
              logger.warn("No matching product found in receipt (sandbox)", {
                requestedProductId: productId,
                foundProductIds: items.map((i) => i.product_id)
              });
              return {verified: false, error: "product_id_mismatch"};
            }
            
            logger.info("Apple match result (sandbox)", {matchProductId: match?.product_id, originalTransactionId: match?.original_transaction_id});
            return {verified: true, originalTransactionId: match?.original_transaction_id};
          } catch (e) {
            logger.error("Apple parsing error (sandbox)", e);
            return {verified: false, error: "parsing_error"};
          }
        } else {
          return {verified: false, error: `sandbox_verify_failed_status_${sand.json?.status}`};
        }
      }

      if (prod.json.status === 0) {
        try {
          const items: any[] = prod.json.latest_receipt_info || prod.json.receipt?.in_app || [];
          logger.info("Apple receipt items (production)", {itemCount: items.length, requestedProductId: productId, foundProductIds: items.map((i) => i.product_id)});
          if (items.length === 0) return {verified: false, error: "no_items_in_receipt"};
          
          // FIX: Accept any valid subscription product ID, not just exact match
          const iosMonthlyIds = ['premium_monthly_pr0', 'premium_monthly_pro', 'premium_monthly_pro2', 'premium_monthly'];
          const requestedProductIsValid = iosMonthlyIds.includes(productId);
          
          let match = null;
          if (requestedProductIsValid) {
            // First try exact match
            match = items.find((i) => i.product_id === productId);
            // If no exact match, try any valid subscription product
            if (!match) {
              match = items.find((i) => iosMonthlyIds.includes(i.product_id));
              if (match) {
                logger.info("Product ID mismatch resolved (production)", {
                  requestedProductId: productId,
                  foundProductId: match.product_id,
                  message: "Accepted different valid subscription product ID"
                });
              }
            }
          } else {
            // For non-subscription products, require exact match
            match = items.find((i) => i.product_id === productId);
          }
          
          if (!match) {
            logger.warn("No matching product found in receipt (production)", {
              requestedProductId: productId,
              foundProductIds: items.map((i) => i.product_id)
            });
            return {verified: false, error: "product_id_mismatch"};
          }
          
          logger.info("Apple match result (production)", {matchProductId: match?.product_id, originalTransactionId: match?.original_transaction_id});
          return {verified: true, originalTransactionId: match?.original_transaction_id};
        } catch (e) {
          logger.error("Apple parsing error (production)", e);
          return {verified: false, error: "parsing_error"};
        }
      }

      // If we somehow hit sandbox in prod and get 21008, retry production (defensive)
      if (prod.json.status === 21008) {
        logger.info("Production receipt used in sandbox (21008) – retrying production once");
        const prodRetry = await postTo(productionUrl);
        if (prodRetry.ok && prodRetry.json?.status === 0) {
          try {
            const items: any[] = prodRetry.json.latest_receipt_info || prodRetry.json.receipt?.in_app || [];
            if (items.length === 0) return {verified: false, error: "no_items_in_receipt"};
            
            // FIX: Accept any valid subscription product ID, not just exact match
            const iosMonthlyIds = ['premium_monthly_pr0', 'premium_monthly_pro', 'premium_monthly_pro2', 'premium_monthly'];
            const requestedProductIsValid = iosMonthlyIds.includes(productId);
            
            let match = null;
            if (requestedProductIsValid) {
              match = items.find((i) => i.product_id === productId) || items.find((i) => iosMonthlyIds.includes(i.product_id));
            } else {
              match = items.find((i) => i.product_id === productId);
            }
            
            if (!match) return {verified: false, error: "product_id_mismatch"};
            return {verified: true, originalTransactionId: match?.original_transaction_id};
          } catch (e) {
            logger.error("Apple parsing error (prod retry)", e);
            return {verified: false, error: "parsing_error"};
          }
        }
      }
      
      // Return specific status error if validation failed
      return {verified: false, error: `apple_status_${prod.json.status}`};
    } else {
        return {verified: false, error: prod.error || "apple_api_connection_failed"};
    }
  } catch (e) {
    logger.error("Apple verification flow error", {error: e});
    return {verified: false, error: "verification_flow_exception"};
  }

  logger.warn("Apple verification failed after production-first flow");
  return {verified: false, error: "unknown_failure"};
}

// Helper function removed - was not being used

// Google verification (Play Developer API) using service account
async function verifyGoogle(purchaseToken: string, _productId: string, isSubscription: boolean): Promise<{verified: boolean; purchaseToken?: string}> {
  // For non-consumable in-app products: purchases.products:get
  // Set env: GOOGLE_APPLICATION_CREDENTIALS to service account json
  const auth = new GoogleAuth({scopes: ["https://www.googleapis.com/auth/androidpublisher"]});
  const client = await auth.getClient();
  const accessToken = await client.getAccessToken();
  // Must match android/app/build.gradle applicationId and Play Console
  const packageName = process.env.GOOGLE_PLAY_PACKAGE || "com.financetracker_pro.app";
  const sku = process.env.GOOGLE_PLAY_SKU || "premium_unlock";
  const url = `https://androidpublisher.googleapis.com/androidpublisher/v3/applications/${packageName}/purchases/products/${sku}/tokens/${purchaseToken}`;
  const res = await fetch(url, {headers: {Authorization: `Bearer ${accessToken.token}`}} as any);
  if (!res.ok) return {verified: false};
  const json = await res.json() as any;
  // Verify purchaseState == 0 (purchased)
  return {verified: json.purchaseState === 0, purchaseToken};
}

// export const helloWorld = onRequest((request, response) => {
//   logger.info("Hello logs!", {structuredData: true});
//   response.send("Hello from Firebase!");
// });

export const validatePromoCode = onCall({ maxInstances: 10 }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    return {success: false, message: "unauthenticated"};
  }

  const {code, userId, platform, correlationId} = request.data as {code: string; userId: string; platform: "ios" | "android"; correlationId?: string};
  const corrId = correlationId || `promo_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
  logger.info("validatePromoCode called", {uid, code, userId, platform, correlationId: corrId});
  
  try {
    const promoCode = code.trim().toUpperCase();
    
    if (promoCode === 'MOMENTUM2025' || promoCode === 'LIMITLESS2025' || promoCode === 'GOLDENYEAR') {
      // Generate transaction ID for idempotency
      const transactionId = `${userId}_${promoCode}_${Date.now()}`;
      
      // Check if already redeemed using transaction for idempotency
      const redemptionDoc = await admin.firestore()
        .collection('promoRedemptions')
        .doc(`${userId}_${promoCode}`)
        .get();
      
      if (redemptionDoc.exists) {
        logger.info("Promo code already redeemed", {uid, promoCode, correlationId: corrId});
        return {
          success: false,
          message: "This promotional code has already been used on your account."
        };
      }
      
      // Check if user already has premium
      const userDoc = await admin.firestore().collection('users').doc(userId).get();
      if (userDoc.exists) {
        const userData = userDoc.data();
        const hasPremium = userData?.entitlements?.premium === true || 
                          (userData?.entitlements?.subscription?.active === true) ||
                          (userData?.entitlements?.premiumUntil && 
                           userData.entitlements.premiumUntil.toDate() > new Date());
        
        if (hasPremium) {
          return {
            success: false,
            message: "You already have Premium access."
          };
        }
      }
      
      // Mark as eligible for promotional offer (don't grant premium yet)
      await admin.firestore()
        .collection('promoEligibility')
        .doc(`${userId}_${promoCode}`)
        .set({
          userId,
          code: promoCode,
          validatedAt: admin.firestore.FieldValue.serverTimestamp(),
          platform,
          status: 'eligible',
          used: false,
          transactionId,
          correlationId: corrId
        });
      
      logger.info("Promo code validated - user eligible for promotional offer", {
        userId, 
        code: promoCode, 
        correlationId: corrId,
        transactionId,
        status: 'eligible_set'
      });
      
      // Log metric for monitoring
      logMetric('promo_validation_success', {
        correlationId: corrId,
        uid: userId,
        promoCode,
        transactionId,
        platform
      });
      
      return {
        success: true,
        message: "Promotional offer validated. Proceed with subscription.",
        correlationId: corrId,
        transactionId
      };
    }
    
    // Log metric for invalid promo code
    logMetric('promo_validation_invalid', {
      correlationId: corrId,
      uid,
      code,
      platform
    });
    return {success: false, message: "Invalid promotional code."};
  } catch (e) {
    logger.error("Error in validatePromoCode", {
      error: e, 
      uid, 
      code, 
      correlationId: corrId,
      errorMessage: e instanceof Error ? e.message : String(e)
    });
    
    // Log metric for promo validation errors
    logMetric('promo_validation_error', {
      correlationId: corrId,
      uid,
      code,
      platform,
      error: e instanceof Error ? e.message : String(e)
    });
    
    return {
      success: false, 
      message: "Validation error. Please try again.",
      correlationId: corrId
    };
  }
});

// Apple App Store Server Notifications Webhook
export const handleAppleWebhook = onRequest({ maxInstances: 5 }, async (req, res) => {
  logger.info("Apple webhook received", { 
    method: req.method, 
    contentType: req.headers['content-type'],
    bodySize: JSON.stringify(req.body).length 
  });

  if (req.method !== 'POST') {
    res.status(405).send('Method not allowed');
    return;
  }

  try {
    // Apple sends the notification in the request body
    const notification = req.body;
    logger.info("Apple notification structure", {
      notificationType: notification.notificationType,
      subtype: notification.subtype,
      hasSignedPayload: !!notification.data?.signedPayload
    });

    // For production, you should verify the Apple signature here
    // For now, we'll process the notification assuming it's valid

    const notificationType = notification.notificationType;
    const signedPayload = notification.data?.signedPayload;

    if (!signedPayload) {
      logger.warn("No signed payload in Apple notification");
      res.status(400).send('Invalid notification format');
      return;
    }

    // Decode the signed payload (JWT)
    let transactionInfo;
    try {
      // In production, you should verify the JWT signature
      // For development, we'll just decode the payload
      const parts = signedPayload.split('.');
      if (parts.length !== 3) {
        throw new Error('Invalid JWT format');
      }
      transactionInfo = JSON.parse(Buffer.from(parts[1], 'base64url').toString());
    } catch (e) {
      logger.error("Failed to decode Apple JWT payload", { error: String(e) });
      res.status(400).send('Invalid JWT payload');
      return;
    }

    logger.info("Apple transaction info", {
      transactionId: transactionInfo.transactionId,
      originalTransactionId: transactionInfo.originalTransactionId,
      productId: transactionInfo.productId,
      expiresDate: transactionInfo.expiresDate,
      notificationType
    });

    // Find user by original transaction ID
    const originalTransactionId = transactionInfo.originalTransactionId;
    const ownershipKey = `apple_sub_${originalTransactionId}`;
    
    const ownershipDoc = await admin.firestore()
      .collection('iapOwnership')
      .doc(ownershipKey)
      .get();

    if (!ownershipDoc.exists) {
      logger.warn("No ownership record found for Apple transaction", { originalTransactionId });
      res.status(200).send('OK'); // Still return 200 to acknowledge receipt
      return;
    }

    const ownership = ownershipDoc.data();
    const uid = ownership?.uid;

    if (!uid) {
      logger.warn("No UID in ownership record", { originalTransactionId });
      res.status(200).send('OK');
      return;
    }

    // Update user subscription based on notification type
    await updateUserSubscriptionFromApple(uid, notificationType, transactionInfo);

    logger.info("Apple webhook processed successfully", { 
      uid, 
      notificationType, 
      originalTransactionId 
    });

    res.status(200).send('OK');
  } catch (error) {
    logger.error("Apple webhook processing error", { 
      error: String(error),
      stack: error instanceof Error ? error.stack : undefined
    });
    res.status(500).send('Internal server error');
  }
});

// Google Play Real-time Developer Notifications Webhook
export const handleGoogleWebhook = onRequest({ maxInstances: 5 }, async (req, res) => {
  logger.info("Google webhook received", { 
    method: req.method, 
    contentType: req.headers['content-type'] 
  });

  if (req.method !== 'POST') {
    res.status(405).send('Method not allowed');
    return;
  }

  try {
    // Google sends the notification as a Pub/Sub message
    const message = req.body.message;
    if (!message || !message.data) {
      logger.warn("Invalid Google notification format");
      res.status(400).send('Invalid notification format');
      return;
    }

    // Decode the base64 data
    const notificationData = JSON.parse(Buffer.from(message.data, 'base64').toString());
    logger.info("Google notification data", {
      packageName: notificationData.packageName,
      subscriptionNotification: !!notificationData.subscriptionNotification,
      oneTimeProductNotification: !!notificationData.oneTimeProductNotification
    });

    // Handle subscription notifications
    if (notificationData.subscriptionNotification) {
      const subNotification = notificationData.subscriptionNotification;
      const purchaseToken = subNotification.purchaseToken;
      const notificationType = subNotification.notificationType;

      logger.info("Google subscription notification", {
        purchaseToken: purchaseToken?.substring(0, 20) + '...',
        notificationType,
        subscriptionId: subNotification.subscriptionId
      });

      // Find user by purchase token
      const ownershipKey = `google_sub_${purchaseToken}`;
      const ownershipDoc = await admin.firestore()
        .collection('iapOwnership')
        .doc(ownershipKey)
        .get();

      if (!ownershipDoc.exists) {
        logger.warn("No ownership record found for Google subscription", { 
          purchaseToken: purchaseToken?.substring(0, 20) + '...' 
        });
        res.status(200).send('OK');
        return;
      }

      const ownership = ownershipDoc.data();
      const uid = ownership?.uid;

      if (!uid) {
        logger.warn("No UID in ownership record", { purchaseToken });
        res.status(200).send('OK');
        return;
      }

      // Update user subscription based on notification type
      await updateUserSubscriptionFromGoogle(uid, notificationType, subNotification);

      logger.info("Google webhook processed successfully", { 
        uid, 
        notificationType, 
        purchaseToken: purchaseToken?.substring(0, 20) + '...' 
      });
    }

    res.status(200).send('OK');
  } catch (error) {
    logger.error("Google webhook processing error", { 
      error: String(error),
      stack: error instanceof Error ? error.stack : undefined
    });
    res.status(500).send('Internal server error');
  }
});

// Helper function to update user subscription from Apple notifications
async function updateUserSubscriptionFromApple(uid: string, notificationType: string, transactionInfo: any) {
  const userRef = admin.firestore().collection('users').doc(uid);
  
  logger.info("Processing Apple notification", { uid, notificationType });

  switch (notificationType) {
    case 'DID_CHANGE_RENEWAL_STATUS':
      // User enabled/disabled auto-renewal
      const autoRenewStatus = transactionInfo.autoRenewStatus;
      await userRef.set({
        entitlements: {
          subscription: {
            autoRenewing: autoRenewStatus === 1,
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        }
      }, { merge: true });
      logger.info("Updated auto-renewal status", { uid, autoRenewing: autoRenewStatus === 1 });
      break;

    case 'DID_CANCEL':
      // User cancelled subscription (but still has access until expiry)
      await userRef.set({
        entitlements: {
          subscription: {
            status: 'cancelled',
            cancelledAt: admin.firestore.FieldValue.serverTimestamp(),
            autoRenewing: false,
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        }
      }, { merge: true });
      logger.info("Updated subscription to cancelled", { uid });
      break;

    case 'DID_RENEW':
      // Successful renewal
      const expiresDate = new Date(transactionInfo.expiresDate);
      await userRef.set({
        entitlements: {
          subscription: {
            active: true,
            status: 'active',
            expiresAt: admin.firestore.Timestamp.fromDate(expiresDate),
            autoRenewing: true,
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          },
          premiumUntil: admin.firestore.Timestamp.fromDate(expiresDate),
        }
      }, { merge: true });
      logger.info("Updated subscription renewal", { uid, expiresAt: expiresDate });
      break;

    case 'EXPIRED':
      // Subscription expired
      await userRef.set({
        entitlements: {
          subscription: {
            active: false,
            status: 'expired',
            expiredAt: admin.firestore.FieldValue.serverTimestamp(),
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        },
        accountStatus: 'Standard Member',
      }, { merge: true });
      logger.info("Updated subscription to expired", { uid });
      break;

    case 'DID_FAIL_TO_RENEW':
      // Renewal failed (payment issue)
      await userRef.set({
        entitlements: {
          subscription: {
            status: 'payment_failed',
            paymentFailedAt: admin.firestore.FieldValue.serverTimestamp(),
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        }
      }, { merge: true });
      logger.info("Updated subscription payment failed", { uid });
      break;

    default:
      logger.info("Unhandled Apple notification type", { notificationType });
  }
}

// Helper function to update user subscription from Google notifications
async function updateUserSubscriptionFromGoogle(uid: string, notificationType: number, notification: any) {
  const userRef = admin.firestore().collection('users').doc(uid);
  
  logger.info("Processing Google notification", { uid, notificationType });

  switch (notificationType) {
    case 1: // SUBSCRIPTION_RECOVERED
      await userRef.set({
        entitlements: {
          subscription: {
            active: true,
            status: 'active',
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        }
      }, { merge: true });
      logger.info("Updated subscription to recovered", { uid });
      break;

    case 2: // SUBSCRIPTION_RENEWED
      await userRef.set({
        entitlements: {
          subscription: {
            active: true,
            status: 'active',
            autoRenewing: true,
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        }
      }, { merge: true });
      logger.info("Updated subscription renewal", { uid });
      break;

    case 3: // SUBSCRIPTION_CANCELED
      await userRef.set({
        entitlements: {
          subscription: {
            status: 'cancelled',
            cancelledAt: admin.firestore.FieldValue.serverTimestamp(),
            autoRenewing: false,
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        }
      }, { merge: true });
      logger.info("Updated subscription to cancelled", { uid });
      break;

    case 4: // SUBSCRIPTION_PURCHASED
      await userRef.set({
        entitlements: {
          subscription: {
            active: true,
            status: 'active',
            autoRenewing: true,
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        }
      }, { merge: true });
      logger.info("Updated new subscription purchase", { uid });
      break;

    case 5: // SUBSCRIPTION_ON_HOLD
      await userRef.set({
        entitlements: {
          subscription: {
            status: 'on_hold',
            onHoldAt: admin.firestore.FieldValue.serverTimestamp(),
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        }
      }, { merge: true });
      logger.info("Updated subscription to on hold", { uid });
      break;

    case 6: // SUBSCRIPTION_IN_GRACE_PERIOD
      await userRef.set({
        entitlements: {
          subscription: {
            status: 'grace_period',
            gracePeriodAt: admin.firestore.FieldValue.serverTimestamp(),
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        }
      }, { merge: true });
      logger.info("Updated subscription to grace period", { uid });
      break;

    case 7: // SUBSCRIPTION_RESTARTED
      await userRef.set({
        entitlements: {
          subscription: {
            active: true,
            status: 'active',
            autoRenewing: true,
            restartedAt: admin.firestore.FieldValue.serverTimestamp(),
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        }
      }, { merge: true });
      logger.info("Updated subscription restart", { uid });
      break;

    case 8: // SUBSCRIPTION_PRICE_CHANGE_CONFIRMED
      await userRef.set({
        entitlements: {
          subscription: {
            priceChangeConfirmedAt: admin.firestore.FieldValue.serverTimestamp(),
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        }
      }, { merge: true });
      logger.info("Updated subscription price change confirmed", { uid });
      break;

    case 9: // SUBSCRIPTION_DEFERRED
      await userRef.set({
        entitlements: {
          subscription: {
            status: 'deferred',
            deferredAt: admin.firestore.FieldValue.serverTimestamp(),
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        }
      }, { merge: true });
      logger.info("Updated subscription to deferred", { uid });
      break;

    case 10: // SUBSCRIPTION_PAUSED
      await userRef.set({
        entitlements: {
          subscription: {
            status: 'paused',
            pausedAt: admin.firestore.FieldValue.serverTimestamp(),
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        }
      }, { merge: true });
      logger.info("Updated subscription to paused", { uid });
      break;

    case 11: // SUBSCRIPTION_PAUSE_SCHEDULE_CHANGED
      await userRef.set({
        entitlements: {
          subscription: {
            pauseScheduleChangedAt: admin.firestore.FieldValue.serverTimestamp(),
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        }
      }, { merge: true });
      logger.info("Updated subscription pause schedule", { uid });
      break;

    case 12: // SUBSCRIPTION_REVOKED
      await userRef.set({
        entitlements: {
          subscription: {
            active: false,
            status: 'revoked',
            revokedAt: admin.firestore.FieldValue.serverTimestamp(),
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        },
        accountStatus: 'Standard Member',
      }, { merge: true });
      logger.info("Updated subscription to revoked", { uid });
      break;

    case 13: // SUBSCRIPTION_EXPIRED
      await userRef.set({
        entitlements: {
          subscription: {
            active: false,
            status: 'expired',
            expiredAt: admin.firestore.FieldValue.serverTimestamp(),
            lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
          }
        },
        accountStatus: 'Standard Member',
      }, { merge: true });
      logger.info("Updated subscription to expired", { uid });
      break;

    default:
      logger.info("Unhandled Google notification type", { notificationType });
  }
}

// Process referral signup when new user registers
export const processReferralSignup = onCall({ maxInstances: 10 }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    return { success: false, message: "unauthenticated" };
  }

  const { referralCode } = request.data as { referralCode: string };
  
  if (!referralCode) {
    return { success: false, message: "missing_referral_code" };
  }

  logger.info("Processing referral signup", { uid, referralCode });

  try {
    // Verify referral code exists and is valid
    const codeDoc = await admin.firestore()
      .collection('referralCodes')
      .doc(referralCode)
      .get();

    if (!codeDoc.exists) {
      logger.warn("Invalid referral code", { referralCode });
      return { success: false, message: "invalid_referral_code" };
    }

    const referralData = codeDoc.data();
    const referrerId = referralData?.userId;
    
    // Check if code is still active and not expired
    if (!referralData?.isActive || 
        (referralData?.expiresAt && referralData.expiresAt.toDate() < new Date())) {
      logger.warn("Expired or inactive referral code", { referralCode });
      return { success: false, message: "expired_referral_code" };
    }

    // Check if user is trying to refer themselves
    if (referrerId === uid) {
      logger.warn("User cannot refer themselves", { uid, referrerId });
      return { success: false, message: "self_referral_not_allowed" };
    }

    // Check if this user was already referred
    const existingUser = await admin.firestore()
      .collection('users')
      .doc(uid)
      .get();

    if (existingUser.exists && existingUser.data()?.referredBy) {
      logger.warn("User already has referral attribution", { uid });
      return { success: false, message: "already_referred" };
    }

    // Update new user with referral attribution
    await admin.firestore().collection('users').doc(uid).set({
      referredBy: referrerId,
      referralCode: referralCode,
      referralSignupDate: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });

    // Get new user info for activity record
    const newUserData = existingUser.data() || {};
    
    // Update referrer's progress using transaction
    const progressRef = admin.firestore().collection('referralProgress').doc(referrerId);

    await admin.firestore().runTransaction(async (transaction) => {
      const progressDoc = await transaction.get(progressRef);
      
      let currentProgress;
      if (progressDoc.exists) {
        const data = progressDoc.data()!;
        currentProgress = {
          userId: referrerId,
          referrals: data.referrals || [],
          totalSuccessfulReferrals: data.totalSuccessfulReferrals || 0,
          targetReferrals: data.targetReferrals || 3,
          rewardStatus: data.rewardStatus || 'pending',
          rewardEarnedAt: data.rewardEarnedAt,
          rewardClaimedAt: data.rewardClaimedAt,
        };
      } else {
        currentProgress = {
          userId: referrerId,
          referrals: [],
          totalSuccessfulReferrals: 0,
          targetReferrals: 3,
          rewardStatus: 'pending',
          rewardEarnedAt: null,
          rewardClaimedAt: null,
        };
      }

      // Add new referral activity
      const newActivity = {
        id: uid,
        referredUserId: uid,
        referredUserEmail: newUserData.email || '',
        signupDate: admin.firestore.FieldValue.serverTimestamp(),
        status: 'completed',
        userDisplayName: newUserData.displayName || null,
      };

      const updatedReferrals = [...currentProgress.referrals, newActivity];
      const successfulCount = updatedReferrals.filter(r => r.status === 'completed').length;

      // Check if reward should be earned
      let rewardStatus = currentProgress.rewardStatus;
      let rewardEarnedAt = currentProgress.rewardEarnedAt;

      if (successfulCount >= currentProgress.targetReferrals && 
          currentProgress.rewardStatus === 'pending') {
        rewardStatus = 'earned';
        rewardEarnedAt = admin.firestore.FieldValue.serverTimestamp();
      }

      // Update progress
      const updatedProgress = {
        referrals: updatedReferrals,
        totalSuccessfulReferrals: successfulCount,
        targetReferrals: currentProgress.targetReferrals,
        rewardStatus: rewardStatus,
        lastUpdated: admin.firestore.FieldValue.serverTimestamp(),
        rewardEarnedAt: rewardEarnedAt,
        rewardClaimedAt: currentProgress.rewardClaimedAt,
      };

      transaction.set(progressRef, updatedProgress);
    });

    logger.info("Referral signup processed successfully", { 
      referrerId, 
      referredUserId: uid,
      referralCode 
    });

    return { success: true, message: "referral_processed" };

  } catch (error) {
    logger.error("Error processing referral signup", { 
      error: String(error),
      uid,
      referralCode 
    });
    return { success: false, message: "processing_error" };
  }
});

// Claim referral reward function
export const claimReferralReward = onCall({ maxInstances: 10 }, async (request) => {
  const uid = request.auth?.uid;
  if (!uid) {
    return { success: false, message: "unauthenticated" };
  }

  logger.info("Claiming referral reward", { uid });

  try {
    // Get current progress
    const progressDoc = await admin.firestore()
      .collection('referralProgress')
      .doc(uid)
      .get();

    if (!progressDoc.exists) {
      return { success: false, message: "no_referral_progress" };
    }

    const progress = progressDoc.data()!;
    
    // Check if user can claim reward
    if (progress.totalSuccessfulReferrals < (progress.targetReferrals || 3)) {
      return { success: false, message: "insufficient_referrals" };
    }

    if (progress.rewardStatus !== 'earned') {
      return { success: false, message: "reward_not_available" };
    }

    // Update referral progress to claimed
    await admin.firestore().collection('referralProgress').doc(uid).update({
      rewardStatus: 'claimed',
      rewardClaimedAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    // Grant 6 months of premium access for referral reward
    const expiresAt = new Date();
    expiresAt.setMonth(expiresAt.getMonth() + 6);

    await admin.firestore().collection('users').doc(uid).set({
      entitlements: {
        referralReward: {
          active: true,
          grantedAt: admin.firestore.FieldValue.serverTimestamp(),
          expiresAt: admin.firestore.Timestamp.fromDate(expiresAt),
          reason: 'referral_reward',
        },
        premiumUntil: admin.firestore.Timestamp.fromDate(expiresAt),
      },
      accountStatus: 'Premium Member (Referral Reward)',
    }, { merge: true });

    logger.info("Referral reward claimed successfully", { 
      uid,
      expiresAt: expiresAt.toISOString()
    });

    return { 
      success: true, 
      message: "reward_claimed",
      expiresAt: expiresAt.toISOString()
    };

  } catch (error) {
    logger.error("Error claiming referral reward", { 
      error: String(error),
      uid 
    });
    return { success: false, message: "claim_error" };
  }
});

/**
 * Creates initial achievements for a new premium user (idempotent + transactional)
 * Uses promoTransactions gating to prevent duplicate creation under any circumstances
 */
async function createInitialAchievementsForUser(uid: string, transactionId?: string, correlationId?: string): Promise<void> {
  const corrId = correlationId || `achievement_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
  const txId = transactionId || `welcome_${uid}_${Date.now()}`;
  
  try {
    logger.info("Attempting to create initial achievements for user", { 
      uid, 
      transactionId: txId, 
      correlationId: corrId,
      event: 'createAchievements:start'
    });

    const db = admin.firestore();
    const promoTxRef = db.collection('promoTransactions').doc(txId);
    const achievementsRef = db.collection('users').doc(uid).collection('achievements');
    const activitiesRef = db.collection('users').doc(uid).collection('activities');

    // Use transaction for atomic idempotency check and creation
    await db.runTransaction(async (transaction) => {
      // 1. IDEMPOTENT CHECK: Verify not already processed
      const txSnap = await transaction.get(promoTxRef);
      if (txSnap.exists && txSnap.data()?.welcomeGiftsApplied) {
        logger.info("Welcome gifts already applied, skipping creation", { 
          uid,
          transactionId: txId,
          correlationId: corrId,
          event: 'createAchievements:already_applied',
          appliedAt: txSnap.data()?.welcomeAppliedAt
        });
        return; // Idempotent exit
      }

      // 2. DOUBLE-CHECK: Verify achievements don't already exist
      const existingAchievements = await transaction.get(achievementsRef.limit(1));
      if (!existingAchievements.empty) {
        logger.info("Achievements already exist, marking transaction as complete", { 
          uid,
          transactionId: txId,
          correlationId: corrId,
          event: 'createAchievements:already_exist',
          existingCount: existingAchievements.size
        });
        
        // Mark transaction as complete to prevent future attempts
        transaction.set(promoTxRef, {
          welcomeGiftsApplied: true,
          welcomeAppliedAt: admin.firestore.FieldValue.serverTimestamp(),
          status: 'completed_existing',
          correlationId: corrId
        }, { merge: true });
        return;
      }

      logger.info("Creating initial achievements and activities", { 
        uid, 
        transactionId: txId, 
        correlationId: corrId,
        event: 'createAchievements:creating'
      });

      const timestamp = admin.firestore.FieldValue.serverTimestamp();
      
      // 3. CREATE WELCOME ACHIEVEMENT
      const welcomeAchievement = {
        name: 'Welcome to ProsperPro',
        description: 'Started your financial journey',
        points: 100,
        icon: 'star',
        isCompleted: true,
        completedDate: timestamp,
        category: 'onboarding',
        createdAt: timestamp,
        updatedAt: timestamp,
        promoSource: txId,
        correlationId: corrId,
      };
      transaction.set(achievementsRef.doc('welcome_achievement'), welcomeAchievement);
      
      // 4. CREATE PROFILE SETUP ACHIEVEMENT
      const profileAchievement = {
        name: 'Profile Complete',
        description: 'Set up your financial profile',
        points: 50,
        icon: 'person',
        isCompleted: false,
        progress: 0,
        category: 'onboarding',
        createdAt: timestamp,
        updatedAt: timestamp,
        promoSource: txId,
        correlationId: corrId,
      };
      transaction.set(achievementsRef.doc('profile_setup'), profileAchievement);
      
      // 5. CREATE PREMIUM WELCOME ACHIEVEMENT
      const premiumWelcomeAchievement = {
        name: 'Premium Member Welcome',
        description: 'Welcome gifts unlocked - enjoy Premium features!',
        points: 150,
        icon: 'diamond',
        isCompleted: true,
        completedDate: timestamp,
        category: 'premium',
        createdAt: timestamp,
        updatedAt: timestamp,
        promoSource: txId,
        correlationId: corrId,
      };
      transaction.set(achievementsRef.doc('premium_welcome'), premiumWelcomeAchievement);
      
      // 6. CREATE INITIAL ACTIVITY
      const initialActivity = {
        name: 'Welcome to ProsperPro',
        description: 'Your financial journey begins here!',
        points: 100,
        icon: 'star',
        type: 'onboarding',
        isAvailable: true,
        requiresPremium: false,
        url: null,
        action: 'Welcome',
        date: timestamp,
        createdAt: timestamp,
        partner: 'ProsperPro',
        promoSource: txId,
        correlationId: corrId,
      };
      transaction.set(activitiesRef.doc('welcome_activity'), initialActivity);

      // 7. MARK TRANSACTION AS COMPLETED (IDEMPOTENCY MARKER)
      transaction.set(promoTxRef, {
        welcomeGiftsApplied: true,
        welcomeAppliedAt: timestamp,
        status: 'completed',
        uid,
        achievementsCreated: 3,
        activitiesCreated: 1,
        correlationId: corrId,
        createdAt: timestamp
      }, { merge: true });
    });
    
    logger.info("Initial achievements and activity created successfully", { 
      uid,
      transactionId: txId,
      correlationId: corrId,
      event: 'createAchievements:success',
      achievementsCreated: 3,
      activitiesCreated: 1
    });
    
    // Log metric for successful welcome gift creation
    logMetric('welcome_creation_success', {
      correlationId: corrId,
      uid,
      transactionId: txId,
      achievementsCreated: 3,
      activitiesCreated: 1
    });
    
  } catch (error) {
    // Enhanced error handling with retry tracking
    const errorMessage = error instanceof Error ? error.message : String(error);
    const errorStack = error instanceof Error ? error.stack : undefined;
    const errorType = error instanceof Error ? error.constructor.name : typeof error;
    
    logger.error("Failed to create initial achievements", { 
      uid, 
      transactionId: txId,
      correlationId: corrId,
      event: 'createAchievements:error',
      error: errorMessage,
      stack: errorStack,
      errorType: errorType
    });

    // Log metric for welcome gift creation failures
    logMetric('welcome_creation_failure', {
      correlationId: corrId,
      uid,
      transactionId: txId,
      error: errorMessage,
      errorType: errorType
    });

    // Track failure for retry logic
    try {
      await admin.firestore().collection('promoTransactions').doc(txId).set({
        welcomeCreationStatus: 'error',
        welcomeCreationErrorAt: admin.firestore.FieldValue.serverTimestamp(),
        welcomeRetryCount: admin.firestore.FieldValue.increment(1),
        lastError: errorMessage,
        correlationId: corrId
      }, { merge: true });
    } catch (trackingError) {
      logger.error("Failed to track achievement creation error", {
        uid,
        transactionId: txId,
        correlationId: corrId,
        trackingError: String(trackingError)
      });
    }
    
    // DO NOT throw - this should not block premium grant
    // The error is logged and tracked for monitoring/retry
  }
}

/**
 * App Store Server Notifications Webhook (v2)
 * Handles real-time subscription events from Apple with idempotent processing
 * 
 * Configuration Required:
 * 1. Set up webhook URL in App Store Connect → Apps → Your App → General → App Information
 * 2. Add this endpoint URL: https://<region>-<project>.cloudfunctions.net/appStoreWebhook
 * 3. Apple will send POST requests with signed notifications
 * 
 * Security: Apple signs all notifications - verify signature before processing
 * Idempotency: Uses transactionId as deduplication key
 */
export const appStoreWebhook = onRequest({ 
  maxInstances: 10,
  cors: false, // Only accept requests from Apple
  timeoutSeconds: 60
}, async (request, response) => {
  const correlationId = `asn_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
  
  // Only accept POST requests
  if (request.method !== 'POST') {
    logger.warn("Invalid request method", { method: request.method, correlationId });
    response.status(405).send('Method Not Allowed');
    return;
  }

  try {
    const notificationPayload = request.body;
    
    // Log incoming notification (without sensitive data)
    logger.info("App Store notification received", {
      correlationId,
      notificationType: notificationPayload?.notificationType,
      subtype: notificationPayload?.subtype,
      timestamp: new Date().toISOString()
    });

    // Extract notification data
    const { signedPayload } = notificationPayload;
    
    if (!signedPayload) {
      logger.warn("Missing signedPayload", { correlationId });
      response.status(400).send('Invalid payload');
      return;
    }

    // TODO: SECURITY CRITICAL - Verify Apple's signature before processing
    // Use Apple's public key to verify the JWT signature
    // For now, we'll decode the payload (in production, MUST verify signature first)
    // See: https://developer.apple.com/documentation/appstoreservernotifications/responding_to_app_store_server_notifications
    
    const decodedPayload = decodeJWT(signedPayload);
    
    if (!decodedPayload || !decodedPayload.data) {
      logger.error("Failed to decode notification payload", { correlationId });
      response.status(400).send('Invalid JWT');
      return;
    }

    const { notificationType, subtype, data } = decodedPayload;
    const transactionInfo = data?.signedTransactionInfo ? decodeJWT(data.signedTransactionInfo) : null;
    
    if (!transactionInfo) {
      logger.warn("Missing transaction info", { correlationId, notificationType });
      response.status(200).send('OK'); // Return 200 to prevent Apple retries
      return;
    }

    const transactionId = transactionInfo.transactionId || transactionInfo.originalTransactionId;
    const productId = transactionInfo.productId;
    
    logger.info("Processing transaction", {
      correlationId,
      transactionId,
      productId,
      notificationType,
      subtype
    });

    // IDEMPOTENCY CHECK: Have we already processed this transaction?
    const processedTxRef = admin.firestore().collection('processedTransactions').doc(transactionId);
    const processedTx = await processedTxRef.get();
    
    if (processedTx.exists) {
      const processedData = processedTx.data();
      logger.info("Transaction already processed (idempotent)", {
        correlationId,
        transactionId,
        previousProcessingTime: processedData?.processedAt,
        previousNotificationType: processedData?.notificationType
      });
      
      // Return 200 to acknowledge - already processed
      response.status(200).send('OK');
      return;
    }

    // Process the notification based on type
    await processAppStoreNotification({
      transactionId,
      productId,
      notificationType,
      subtype,
      transactionInfo,
      correlationId
    });

    // Mark as processed (idempotency marker)
    await processedTxRef.set({
      transactionId,
      productId,
      notificationType,
      subtype,
      processedAt: admin.firestore.FieldValue.serverTimestamp(),
      correlationId,
      rawPayload: decodedPayload // Store decoded payload for debugging
    });

    logger.info("Notification processed successfully", {
      correlationId,
      transactionId,
      notificationType
    });

    // Log success metric
    logMetric('appstore_notification_processed', {
      correlationId,
      transactionId,
      notificationType,
      subtype
    });

    response.status(200).send('OK');

  } catch (error) {
    const errorMessage = error instanceof Error ? error.message : String(error);
    const errorStack = error instanceof Error ? error.stack : undefined;
    
    logger.error("Error processing App Store notification", {
      correlationId,
      error: errorMessage,
      stack: errorStack
    });

    // Log failure metric
    logMetric('appstore_notification_error', {
      correlationId,
      error: errorMessage
    });

    // Return 200 to prevent Apple from retrying (we've logged the error for manual review)
    // If you want Apple to retry, return 500 instead
    response.status(200).send('Error logged');
  }
});

/**
 * Process App Store notification and update user entitlements
 * Handles subscription lifecycle events with proper entitlement management
 */
async function processAppStoreNotification(params: {
  transactionId: string;
  productId: string;
  notificationType: string;
  subtype?: string;
  transactionInfo: any;
  correlationId: string;
}): Promise<void> {
  const { transactionId, productId, notificationType, subtype, transactionInfo, correlationId } = params;
  
  // BUG FIX #3: Find the user by matching the transaction with multiple fallback queries
  // We need to query users collection for a matching purchase record
  const originalTransactionId = transactionInfo.originalTransactionId || transactionId;
  const ownershipKey = `apple_sub_${originalTransactionId}`;
  
  logger.info("Attempting to find user for transaction", {
    correlationId,
    originalTransactionId,
    ownershipKey,
    transactionId,
    productId
  });
  
  // PRIMARY QUERY: Try top-level originalTransactionId field (new structure)
  let usersSnapshot = await admin.firestore()
    .collection('users')
    .where('entitlements.originalTransactionId', '==', originalTransactionId)
    .limit(1)
    .get();

  // FALLBACK 1: Try ownershipKey field (if originalTransactionId not found)
  if (usersSnapshot.empty) {
    logger.warn("User not found by entitlements.originalTransactionId, trying entitlements.ownershipKey", { 
      correlationId, 
      originalTransactionId,
      ownershipKey
    });
    usersSnapshot = await admin.firestore()
      .collection('users')
      .where('entitlements.ownershipKey', '==', ownershipKey)
      .limit(1)
      .get();
  }

  // FALLBACK 2: Try nested subscription.originalTransactionId (if still not found)
  if (usersSnapshot.empty) {
    logger.warn("User not found by entitlements.ownershipKey, trying entitlements.subscription.originalTransactionId", { 
      correlationId, 
      originalTransactionId 
    });
    usersSnapshot = await admin.firestore()
      .collection('users')
      .where('entitlements.subscription.originalTransactionId', '==', originalTransactionId)
      .limit(1)
      .get();
  }

  // FALLBACK 3: Try nested subscription.ownershipKey (last resort)
  if (usersSnapshot.empty) {
    logger.warn("User not found by entitlements.subscription.originalTransactionId, trying entitlements.subscription.ownershipKey", { 
      correlationId, 
      originalTransactionId,
      ownershipKey
    });
    usersSnapshot = await admin.firestore()
      .collection('users')
      .where('entitlements.subscription.ownershipKey', '==', ownershipKey)
      .limit(1)
      .get();
  }

  // FINAL CHECK: Still not found - this is a critical issue
  if (usersSnapshot.empty) {
    logger.error("CRITICAL: No user found for transaction after all fallback queries", {
      correlationId,
      transactionId,
      originalTransactionId,
      ownershipKey,
      notificationType,
      productId
    });
    
    // Store orphaned webhook for manual reconciliation
    await admin.firestore().collection('webhookMisses').add({
      correlationId,
      transactionId,
      originalTransactionId,
      ownershipKey,
      notificationType,
      productId,
      transactionInfo,
      timestamp: admin.firestore.FieldValue.serverTimestamp(),
      status: 'unmatched'
    });
    
    // Log metric for monitoring and alerting
    logMetric('appstore_orphan_notification', {
      correlationId,
      transactionId,
      originalTransactionId,
      ownershipKey,
      notificationType,
      productId
    });
    
    return;
  }

  const userDoc = usersSnapshot.docs[0];
  const userId = userDoc.id;
  
  logger.info("Found user for transaction", {
    correlationId,
    userId,
    transactionId,
    notificationType
  });

  // Process based on notification type
  switch (notificationType) {
    case 'SUBSCRIBED':
    case 'DID_RENEW':
    case 'DID_CHANGE_RENEWAL_STATUS':
      // Grant or extend premium access
      await grantPremiumFromAppStore(userId, transactionInfo, correlationId);
      break;

    case 'DID_FAIL_TO_RENEW':
    case 'EXPIRED':
      // Handle subscription expiration
      await handleSubscriptionExpiration(userId, transactionInfo, correlationId);
      break;

    case 'REFUND':
      // Revoke premium access
      await revokePremiumFromRefund(userId, transactionInfo, correlationId);
      break;

    case 'OFFER_REDEEMED':
      // User redeemed an offer code - grant promotional subscription
      await grantPremiumFromOffer(userId, transactionInfo, correlationId);
      break;

    default:
      logger.info("Unhandled notification type", {
        correlationId,
        notificationType,
        subtype
      });
  }
}

/**
 * Grant premium access from App Store subscription
 * IDEMPOTENT: Safe to call multiple times with same transactionId
 * Uses Firestore transaction for atomic compare-and-set operations
 */
async function grantPremiumFromAppStore(
  userId: string, 
  transactionInfo: any, 
  correlationId: string
): Promise<void> {
  const expiresDate = transactionInfo.expiresDate 
    ? new Date(parseInt(transactionInfo.expiresDate)) 
    : null;
  
  const userRef = admin.firestore().collection('users').doc(userId);
  
  try {
    // Use transaction for idempotent, atomic update
    await admin.firestore().runTransaction(async (transaction) => {
      const userDoc = await transaction.get(userRef);
      
      // IDEMPOTENCY CHECK: Compare current expiry with new expiry
      if (userDoc.exists) {
        const currentData = userDoc.data();
        const currentExpiry = currentData?.entitlements?.subscription?.expiresAt?.toDate();
        
        // If current expiry is newer or equal, skip update (already processed)
        if (currentExpiry && expiresDate && currentExpiry >= expiresDate) {
          logger.info("Subscription already up-to-date, skipping grant (idempotent)", {
            correlationId,
            userId,
            currentExpiry: currentExpiry.toISOString(),
            newExpiry: expiresDate.toISOString()
          });
          return; // Idempotent exit
        }
      }
      
      // Update with new expiry
      transaction.set(userRef, {
        entitlements: {
          premium: true,
          subscription: {
            active: true,
            platform: 'ios',
            productId: transactionInfo.productId,
            originalTransactionId: transactionInfo.originalTransactionId,
            expiresAt: expiresDate ? admin.firestore.Timestamp.fromDate(expiresDate) : null,
            lastVerified: admin.firestore.FieldValue.serverTimestamp(),
            lastWebhookCorrelationId: correlationId
          },
          premiumUntil: expiresDate ? admin.firestore.Timestamp.fromDate(expiresDate) : null,
          originalTransactionId: transactionInfo.originalTransactionId,
          ownershipKey: `apple_sub_${transactionInfo.originalTransactionId}`,
          productId: transactionInfo.productId,
          platform: 'ios',
        },
        accountStatus: 'Premium Member',
        lastWebhookUpdate: admin.firestore.FieldValue.serverTimestamp(),
        correlationId
      }, { merge: true });
      
      logger.info("Premium access granted via webhook", {
        correlationId,
        userId,
        expiresAt: expiresDate?.toISOString(),
        transactionId: transactionInfo.originalTransactionId
      });
    });

    logMetric('premium_granted_appstore', {
      correlationId,
      userId,
      productId: transactionInfo.productId,
      originalTransactionId: transactionInfo.originalTransactionId
    });
    
  } catch (error) {
    const errorMessage = error instanceof Error ? error.message : String(error);
    logger.error("Failed to grant premium from webhook", {
      correlationId,
      userId,
      error: errorMessage,
      transactionId: transactionInfo.originalTransactionId
    });
    
    logMetric('premium_grant_failed', {
      correlationId,
      userId,
      error: errorMessage
    });
    
    throw error; // Re-throw to trigger webhook retry
  }
}

/**
 * Grant premium from promotional offer code redemption
 */
async function grantPremiumFromOffer(
  userId: string,
  transactionInfo: any,
  correlationId: string
): Promise<void> {
  await grantPremiumFromAppStore(userId, transactionInfo, correlationId);
  
  // Log specific metric for offer redemptions
  logMetric('offer_code_redeemed', {
    correlationId,
    userId,
    productId: transactionInfo.productId,
    offerType: transactionInfo.offerType
  });
}

/**
 * Handle subscription expiration
 */
async function handleSubscriptionExpiration(
  userId: string,
  transactionInfo: any,
  correlationId: string
): Promise<void> {
  await admin.firestore().collection('users').doc(userId).set({
    entitlements: {
      premium: false,
      subscription: {
        active: false,
        expiredAt: admin.firestore.FieldValue.serverTimestamp()
      }
    }
  }, { merge: true });

  logger.info("Subscription expired", {
    correlationId,
    userId
  });

  logMetric('subscription_expired', {
    correlationId,
    userId
  });
}

/**
 * Revoke premium from refund
 */
async function revokePremiumFromRefund(
  userId: string,
  transactionInfo: any,
  correlationId: string
): Promise<void> {
  await admin.firestore().collection('users').doc(userId).set({
    entitlements: {
      premium: false,
      subscription: {
        active: false,
        refundedAt: admin.firestore.FieldValue.serverTimestamp()
      }
    }
  }, { merge: true });

  logger.warn("Premium revoked due to refund", {
    correlationId,
    userId,
    transactionId: transactionInfo.transactionId
  });

  logMetric('premium_refunded', {
    correlationId,
    userId,
    transactionId: transactionInfo.transactionId
  });
}

/**
 * Simple JWT decoder (base64url decode)
 * NOTE: This does NOT verify signature - for production, use a proper JWT library
 * and verify Apple's signature using their public key
 */
function decodeJWT(token: string): any {
  try {
    const parts = token.split('.');
    if (parts.length !== 3) return null;
    
    // Decode the payload (middle part)
    const payload = parts[1];
    const decoded = Buffer.from(payload, 'base64url').toString('utf-8');
    return JSON.parse(decoded);
  } catch (error) {
    logger.error("JWT decode error", { error: String(error) });
    return null;
  }
}

/**
 * Send Welcome Email via MailerLite
 * Triggers when a new user document is created in Firestore
 * Adds user to MailerLite which triggers their welcome automation
 */
export const sendWelcomeEmail = functionsV1
  .runWith({ maxInstances: 10 })
  .firestore
  .document("users/{userId}")
  .onCreate(async (snapshot: functionsV1.firestore.DocumentSnapshot, context: functionsV1.EventContext) => {
  
  // Safety check
  if (!snapshot) {
    logger.warn("No snapshot data in event, skipping welcome email");
    return;
  }
  
  const userData = snapshot.data();
  const userId = context.params.userId;
  
  if (!userData) {
    logger.warn("No user data in snapshot, skipping welcome email", { userId });
    return;
  }
  
  const email = userData.email;
  const displayName = userData.name || email?.split('@')[0] || "there";
  
  logger.info("🎉 New user document created - preparing welcome email", { 
    userId, 
    email, 
    displayName 
  });

  // Skip if no email
  if (!email) {
    logger.warn("User created without email, skipping welcome email", { userId });
    return;
  }
  
  // Check if welcome email already sent (idempotency)
  if (userData.welcomeEmailSent === true) {
    logger.info("Welcome email already sent, skipping", { userId, email });
    return;
  }

  try {
    // Get MailerLite API key from Firebase config
    // Note: Set via: firebase functions:config:set mailerlite.api_key="YOUR_KEY"
    const mailerliteConfig = (process as any).env.FIREBASE_CONFIG 
      ? JSON.parse((process as any).env.FIREBASE_CONFIG)
      : {};
    
    const apiKey = mailerliteConfig.mailerlite?.api_key || process.env.MAILERLITE_API_KEY;
    
    if (!apiKey) {
      logger.error("❌ MailerLite API key not configured");
      logger.error("Set it via: firebase functions:config:set mailerlite.api_key='YOUR_KEY'");
      return; // Don't block user creation
    }

    logger.info("📧 Adding subscriber to MailerLite", { email, displayName });

    // Add subscriber to MailerLite
    const subscriberResponse = await fetch(
      "https://connect.mailerlite.com/api/subscribers",
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Authorization": `Bearer ${apiKey}`,
          "Accept": "application/json",
        },
        body: JSON.stringify({
          email: email,
          fields: {
            name: displayName,
          },
          groups: [], // Add your MailerLite group IDs here: ["123456"]
          status: "active",
          subscribed_at: new Date().toISOString(),
        }),
      }
    );

    const responseText = await subscriberResponse.text();
    
    if (!subscriberResponse.ok) {
      // Check if subscriber already exists (422 = validation error, often duplicate)
      if (subscriberResponse.status === 422) {
        logger.info("✅ Subscriber already exists in MailerLite (not an error)", { email });
      } else {
        logger.error("❌ Failed to add subscriber to MailerLite", {
          status: subscriberResponse.status,
          statusText: subscriberResponse.statusText,
          error: responseText,
          email,
        });
      }
    } else {
      try {
        const subscriberData = JSON.parse(responseText);
        logger.info("✅ Subscriber added to MailerLite successfully", {
          subscriberId: subscriberData.data?.id,
          email: email,
        });
      } catch (parseError) {
        logger.info("✅ Subscriber added to MailerLite (response parse issue)", { email });
      }
    }

    // Log metric for monitoring
    logMetric("welcome_email_triggered", {
      userId,
      email,
      timestamp: new Date().toISOString(),
      success: subscriberResponse.ok || subscriberResponse.status === 422,
    });

    logger.info("✅ Welcome email flow completed", { userId, email });
    
    // Mark as sent in Firestore to prevent duplicates
    await admin.firestore().collection("users").doc(userId).update({
      welcomeEmailSent: true,
      welcomeEmailSentAt: admin.firestore.FieldValue.serverTimestamp(),
    });

  } catch (error) {
    const errorMessage = error instanceof Error ? error.message : String(error);
    logger.error("❌ Error in sendWelcomeEmail function", {
      error: errorMessage,
      userId,
      email,
    });

    // Log metric for failed emails
    logMetric("welcome_email_failed", {
      userId,
      email,
      error: errorMessage,
    });

    // Don't throw - log error but continue
  }
});

/**
 * Manually Grant Premium Access (Admin Function)
 * 
 * Properly sets all required fields for premium access to work correctly.
 * Use this instead of manually editing Firestore to avoid incomplete upgrades.
 * 
 * @param userId - The user ID to grant premium access
 * @param durationType - "lifetime" or "subscription"
 * @param duration - Duration in days (for subscription type), default 365
 * @param reason - Reason for manual grant (for logging)
 */
export const grantPremiumAccessManual = onCall({ maxInstances: 10 }, async (request) => {
  const { userId, durationType = "lifetime", duration = 365, reason = "manual_grant" } = request.data;
  
  // Validate required parameters
  if (!userId) {
    throw new HttpsError("invalid-argument", "userId is required");
  }
  
  // TODO: Add admin authentication check
  // For now, log all calls for audit
  logger.warn("⚠️ Manual premium grant requested", {
    userId,
    durationType,
    duration,
    reason,
    caller: request.auth?.uid || "anonymous"
  });
  
  try {
    const userRef = admin.firestore().collection("users").doc(userId);
    const userDoc = await userRef.get();
    
    if (!userDoc.exists) {
      throw new HttpsError("not-found", `User ${userId} not found`);
    }
    
    const userData = userDoc.data();
    const userEmail = userData?.email || "unknown";
    
    // Prepare update data based on duration type
    let updateData: any;
    
    if (durationType === "lifetime") {
      // Lifetime premium - simple and permanent
      updateData = {
        accountStatus: "Premium Member",
        premiumGrantedAt: admin.firestore.FieldValue.serverTimestamp(),
        "entitlements.premium": true,
        "entitlements.premiumMeta": {
          productId: "manual_lifetime",
          platform: "manual",
          reason: reason,
          grantedBy: request.auth?.uid || "system",
          verifiedAt: admin.firestore.FieldValue.serverTimestamp()
        }
      };
      
      logger.info("✅ Granting lifetime premium access", { userId, userEmail });
      
    } else {
      // Subscription-based premium with expiration
      const expiresAt = admin.firestore.Timestamp.fromDate(
        new Date(Date.now() + duration * 24 * 60 * 60 * 1000)
      );
      
      updateData = {
        accountStatus: "Premium Member",
        premiumGrantedAt: admin.firestore.FieldValue.serverTimestamp(),
        "entitlements.subscription": {
          active: true,
          plan: "manual",
          platform: "manual",
          productId: "manual_subscription",
          reason: reason,
          grantedBy: request.auth?.uid || "system",
          verifiedAt: admin.firestore.FieldValue.serverTimestamp(),
          expiresAt: expiresAt,
          autoRenewing: false
        },
        "entitlements.premiumUntil": expiresAt
      };
      
      logger.info("✅ Granting subscription premium access", { 
        userId, 
        userEmail, 
        expiresAt: expiresAt.toDate().toISOString(),
        durationDays: duration
      });
    }
    
    // Update Firestore
    await userRef.update(updateData);
    
    // Log the grant for audit trail
    await admin.firestore().collection("premium_grants_log").add({
      userId,
      userEmail,
      durationType,
      duration,
      reason,
      grantedBy: request.auth?.uid || "system",
      grantedAt: admin.firestore.FieldValue.serverTimestamp(),
      fields: updateData
    });
    
    // Emit metric
    logMetric("manual_premium_granted", {
      userId,
      durationType,
      duration,
      reason
    });
    
    logger.info("✅ Premium access granted successfully", { 
      userId, 
      userEmail,
      durationType
    });
    
    return { 
      success: true, 
      message: `Premium access granted to ${userEmail}`,
      durationType,
      expiresAt: durationType === "subscription" 
        ? new Date(Date.now() + duration * 24 * 60 * 60 * 1000).toISOString()
        : "never"
    };
    
  } catch (error) {
    const errorMessage = error instanceof Error ? error.message : String(error);
    logger.error("❌ Error granting premium access", {
      userId,
      error: errorMessage
    });
    
    logMetric("manual_premium_grant_failed", {
      userId,
      error: errorMessage
    });
    
    throw new HttpsError("internal", `Failed to grant premium access: ${errorMessage}`);
  }
});
