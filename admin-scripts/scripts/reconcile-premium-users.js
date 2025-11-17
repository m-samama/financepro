/**
 * Reconciliation Script for Premium User Entitlements
 * 
 * PURPOSE:
 * This script fixes users who upgraded to Premium but had their status not properly
 * recorded in Firestore due to the webhook bug. It also backfills the new data model
 * fields (top-level originalTransactionId, ownershipKey, etc.) for all existing users.
 * 
 * WHAT IT DOES:
 * 1. Identifies users with active subscriptions missing top-level transaction fields
 * 2. Backfills originalTransactionId and ownershipKey to top-level entitlements
 * 3. Finds orphaned webhook notifications and attempts to match them to users
 * 4. Updates accountStatus to "Premium Member" for users with active subscriptions
 * 5. Generates a detailed report of all changes
 * 
 * USAGE:
 * node admin-scripts/scripts/reconcile-premium-users.js [--dry-run] [--limit=N]
 * 
 * OPTIONS:
 * --dry-run    : Show what would be changed without making actual changes
 * --limit=N    : Process only N users (useful for testing)
 * --affected-window=DAYS : Check users created within last N days (default: 30)
 * 
 * EXAMPLES:
 * # Dry run to see what would change
 * node admin-scripts/scripts/reconcile-premium-users.js --dry-run
 * 
 * # Process first 10 users only
 * node admin-scripts/scripts/reconcile-premium-users.js --dry-run --limit=10
 * 
 * # Process all users (CAUTION: Use after testing)
 * node admin-scripts/scripts/reconcile-premium-users.js
 */

const admin = require('firebase-admin');
const path = require('path');

// Initialize Firebase Admin
const serviceAccount = require(path.join(__dirname, '../lib/firebase-admin.js'));

if (!admin.apps.length) {
  admin.initializeApp({
    credential: admin.credential.cert(serviceAccount),
  });
}

const db = admin.firestore();

// Parse command line arguments
const args = process.argv.slice(2);
const isDryRun = args.includes('--dry-run');
const limitMatch = args.find(arg => arg.startsWith('--limit='));
const limit = limitMatch ? parseInt(limitMatch.split('=')[1]) : null;
const affectedWindowMatch = args.find(arg => arg.startsWith('--affected-window='));
const affectedWindowDays = affectedWindowMatch ? parseInt(affectedWindowMatch.split('=')[1]) : 30;

console.log('\n════════════════════════════════════════════════════════════════');
console.log('   Premium User Reconciliation Script');
console.log('════════════════════════════════════════════════════════════════');
console.log(`Mode: ${isDryRun ? '🔍 DRY RUN (no changes)' : '✏️  LIVE UPDATE'}`);
console.log(`Limit: ${limit || 'No limit (all users)'}`);
console.log(`Affected Window: Last ${affectedWindowDays} days`);
console.log('════════════════════════════════════════════════════════════════\n');

// Stats tracking
const stats = {
  totalProcessed: 0,
  needsUpdate: 0,
  updated: 0,
  errors: 0,
  skipped: 0,
  orphanedWebhooks: 0,
  matchedOrphans: 0,
  changes: []
};

/**
 * Check if user needs data migration
 */
function needsMigration(userData) {
  const entitlements = userData.entitlements || {};
  const subscription = entitlements.subscription || {};
  
  // Check if subscription is active
  const hasActiveSubscription = subscription.active === true;
  
  // Check if top-level fields are missing
  const missingTopLevel = !entitlements.originalTransactionId || 
                           !entitlements.ownershipKey ||
                           !entitlements.productId;
  
  // Check if nested fields exist (for migration)
  const hasNestedData = subscription.originalTransactionId || subscription.ownershipKey;
  
  // Check if accountStatus doesn't match subscription status
  const wrongAccountStatus = hasActiveSubscription && userData.accountStatus !== 'Premium Member';
  
  return {
    needsMigration: hasActiveSubscription && (missingTopLevel || wrongAccountStatus),
    hasActiveSubscription,
    missingTopLevel,
    hasNestedData,
    wrongAccountStatus
  };
}

/**
 * Build update object for user document
 */
function buildUpdateObject(userData) {
  const subscription = userData.entitlements?.subscription || {};
  const updates = {};
  
  // Extract transaction identifiers from nested structure
  const originalTransactionId = subscription.originalTransactionId;
  const ownershipKey = subscription.ownershipKey;
  const productId = subscription.productId;
  const platform = subscription.platform || 'ios';
  
  // Build top-level fields
  if (originalTransactionId) {
    updates['entitlements.originalTransactionId'] = originalTransactionId;
  }
  
  if (ownershipKey) {
    updates['entitlements.ownershipKey'] = ownershipKey;
  }
  
  if (productId) {
    updates['entitlements.productId'] = productId;
    updates['entitlements.platform'] = platform;
  }
  
  // Fix accountStatus if subscription is active
  if (subscription.active === true && userData.accountStatus !== 'Premium Member') {
    updates['accountStatus'] = 'Premium Member';
  }
  
  // Add reconciliation metadata
  updates['reconciledAt'] = admin.firestore.FieldValue.serverTimestamp();
  updates['reconciledBy'] = 'reconcile-premium-users.js';
  
  return updates;
}

/**
 * Process a single user document
 */
async function processUser(userDoc) {
  const userId = userDoc.id;
  const userData = userDoc.data();
  const userEmail = userData.email || 'unknown';
  
  stats.totalProcessed++;
  
  const check = needsMigration(userData);
  
  if (!check.needsMigration) {
    stats.skipped++;
    console.log(`⏭️  Skipped ${userEmail} - no migration needed`);
    return;
  }
  
  stats.needsUpdate++;
  
  const updates = buildUpdateObject(userData);
  const changeDescription = Object.keys(updates)
    .filter(key => key !== 'reconciledAt' && key !== 'reconciledBy')
    .map(key => `${key}: ${JSON.stringify(updates[key])}`)
    .join(', ');
  
  console.log(`📝 User ${userEmail}:`);
  console.log(`   Updates: ${changeDescription}`);
  
  stats.changes.push({
    userId,
    email: userEmail,
    changes: changeDescription,
    timestamp: new Date().toISOString()
  });
  
  if (!isDryRun) {
    try {
      await db.collection('users').doc(userId).update(updates);
      stats.updated++;
      console.log(`   ✅ Updated successfully`);
    } catch (error) {
      stats.errors++;
      console.error(`   ❌ Error updating: ${error.message}`);
      stats.changes[stats.changes.length - 1].error = error.message;
    }
  } else {
    console.log(`   🔍 [DRY RUN] Would update`);
  }
  
  console.log('');
}

/**
 * Find and process orphaned webhook notifications
 */
async function processOrphanedWebhooks() {
  console.log('\n🔍 Searching for orphaned webhook notifications...\n');
  
  try {
    const webhookMissesSnapshot = await db.collection('webhookMisses')
      .where('status', '==', 'unmatched')
      .orderBy('timestamp', 'desc')
      .limit(100)
      .get();
    
    stats.orphanedWebhooks = webhookMissesSnapshot.size;
    
    if (stats.orphanedWebhooks === 0) {
      console.log('✅ No orphaned webhooks found\n');
      return;
    }
    
    console.log(`Found ${stats.orphanedWebhooks} orphaned webhooks\n`);
    
    for (const webhookDoc of webhookMissesSnapshot.docs) {
      const webhookData = webhookDoc.data();
      const originalTransactionId = webhookData.originalTransactionId;
      const ownershipKey = webhookData.ownershipKey;
      
      console.log(`📱 Webhook: ${originalTransactionId}`);
      console.log(`   Type: ${webhookData.notificationType}`);
      console.log(`   Product: ${webhookData.productId}`);
      
      // Try to find user by checking iapOwnership collection
      const ownershipSnapshot = await db.collection('iapOwnership')
        .doc(ownershipKey)
        .get();
      
      if (ownershipSnapshot.exists) {
        const ownershipData = ownershipSnapshot.data();
        const userId = ownershipData.uid;
        
        console.log(`   ✅ Found owner: ${userId}`);
        stats.matchedOrphans++;
        
        // Get user document
        const userDoc = await db.collection('users').doc(userId).get();
        
        if (userDoc.exists) {
          const userData = userDoc.data();
          console.log(`   User: ${userData.email || 'unknown'}`);
          
          // Update user with webhook data if needed
          const updates = {
            'entitlements.originalTransactionId': originalTransactionId,
            'entitlements.ownershipKey': ownershipKey,
            'entitlements.productId': webhookData.productId,
            'entitlements.platform': 'ios',
            'webhookReconciled': true,
            'webhookReconciledAt': admin.firestore.FieldValue.serverTimestamp()
          };
          
          if (!isDryRun) {
            try {
              await db.collection('users').doc(userId).update(updates);
              
              // Mark webhook as matched
              await db.collection('webhookMisses').doc(webhookDoc.id).update({
                status: 'matched',
                matchedUserId: userId,
                matchedAt: admin.firestore.FieldValue.serverTimestamp()
              });
              
              console.log(`   ✅ User updated and webhook marked as matched`);
            } catch (error) {
              console.error(`   ❌ Error: ${error.message}`);
            }
          } else {
            console.log(`   🔍 [DRY RUN] Would update user and mark webhook as matched`);
          }
        }
      } else {
        console.log(`   ⚠️  No ownership record found`);
      }
      
      console.log('');
    }
  } catch (error) {
    console.error(`❌ Error processing orphaned webhooks: ${error.message}`);
  }
}

/**
 * Find users created during the affected window
 */
async function getAffectedUsers() {
  const cutoffDate = new Date();
  cutoffDate.setDate(cutoffDate.getDate() - affectedWindowDays);
  
  console.log(`\n🔍 Searching for users with active subscriptions...\n`);
  
  let query = db.collection('users')
    .where('entitlements.subscription.active', '==', true);
  
  if (limit) {
    query = query.limit(limit);
  }
  
  const snapshot = await query.get();
  
  console.log(`Found ${snapshot.size} users with active subscriptions\n`);
  
  return snapshot;
}

/**
 * Generate and display final report
 */
function displayReport() {
  console.log('\n════════════════════════════════════════════════════════════════');
  console.log('   RECONCILIATION REPORT');
  console.log('════════════════════════════════════════════════════════════════\n');
  
  console.log(`Total Users Processed:     ${stats.totalProcessed}`);
  console.log(`Users Needing Update:      ${stats.needsUpdate}`);
  console.log(`Users Successfully Updated: ${stats.updated}`);
  console.log(`Users Skipped:             ${stats.skipped}`);
  console.log(`Errors:                    ${stats.errors}`);
  console.log('');
  console.log(`Orphaned Webhooks Found:   ${stats.orphanedWebhooks}`);
  console.log(`Orphaned Webhooks Matched: ${stats.matchedOrphans}`);
  
  if (stats.changes.length > 0) {
    console.log('\n────────────────────────────────────────────────────────────────');
    console.log('   DETAILED CHANGES');
    console.log('────────────────────────────────────────────────────────────────\n');
    
    stats.changes.forEach((change, index) => {
      console.log(`${index + 1}. ${change.email}`);
      console.log(`   Changes: ${change.changes}`);
      if (change.error) {
        console.log(`   ❌ Error: ${change.error}`);
      }
      console.log('');
    });
  }
  
  console.log('════════════════════════════════════════════════════════════════');
  
  if (isDryRun) {
    console.log('\n⚠️  This was a DRY RUN. No changes were made.');
    console.log('   Run without --dry-run to apply these changes.\n');
  } else {
    console.log('\n✅ Reconciliation complete!\n');
  }
}

/**
 * Save report to file
 */
async function saveReport() {
  const fs = require('fs');
  const reportPath = path.join(__dirname, `../reconciliation-report-${Date.now()}.json`);
  
  const report = {
    timestamp: new Date().toISOString(),
    mode: isDryRun ? 'dry-run' : 'live',
    stats,
    changes: stats.changes
  };
  
  fs.writeFileSync(reportPath, JSON.stringify(report, null, 2));
  console.log(`📄 Full report saved to: ${reportPath}\n`);
}

/**
 * Main execution
 */
async function main() {
  try {
    // Step 1: Process users with active subscriptions
    const usersSnapshot = await getAffectedUsers();
    
    for (const userDoc of usersSnapshot.docs) {
      await processUser(userDoc);
    }
    
    // Step 2: Process orphaned webhooks
    await processOrphanedWebhooks();
    
    // Step 3: Display report
    displayReport();
    
    // Step 4: Save report to file
    await saveReport();
    
  } catch (error) {
    console.error('\n❌ Fatal error:', error);
    process.exit(1);
  }
  
  process.exit(0);
}

// Run the script
main();

