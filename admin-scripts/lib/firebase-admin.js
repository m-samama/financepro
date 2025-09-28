const admin = require('firebase-admin');
const chalk = require('chalk');

// Initialize Firebase Admin SDK
function initializeAdmin() {
  try {
    // Check if already initialized
    if (admin.apps.length > 0) {
      return admin.app();
    }

    // Initialize with service account or default credentials
    if (process.env.GOOGLE_APPLICATION_CREDENTIALS) {
      admin.initializeApp({
        credential: admin.credential.applicationDefault(),
        projectId: process.env.GCLOUD_PROJECT || 'finance-tracker-pro1'
      });
    } else {
      // Use default credentials (for local development)
      admin.initializeApp({
        projectId: process.env.GCLOUD_PROJECT || 'finance-tracker-pro1'
      });
    }

    console.log(chalk.green('✅ Firebase Admin SDK initialized'));
    return admin.app();
  } catch (error) {
    console.error(chalk.red('❌ Failed to initialize Firebase Admin SDK:'), error.message);
    process.exit(1);
  }
}

// Get Firestore instance
function getFirestore() {
  const app = initializeAdmin();
  return admin.firestore();
}

// Generate unique ID
function generateId(prefix = '') {
  const timestamp = Date.now();
  const random = Math.random().toString(36).substr(2, 9);
  return prefix ? `${prefix}_${timestamp}_${random}` : `${timestamp}_${random}`;
}

// Validate required fields
function validateRequired(fields, data) {
  const missing = fields.filter(field => !data[field]);
  if (missing.length > 0) {
    throw new Error(`Missing required fields: ${missing.join(', ')}`);
  }
}

// Log admin action
async function logAdminAction(adminId, action, resource, details = {}) {
  try {
    const db = getFirestore();
    const auditLog = {
      adminId,
      action,
      resource,
      details,
      timestamp: admin.firestore.FieldValue.serverTimestamp(),
      correlationId: generateId('audit'),
      ipAddress: details.ipAddress || 'unknown',
      userAgent: details.userAgent || 'admin-script',
      success: details.success !== false
    };

    await db.collection('admin_logs').add(auditLog);
    console.log(chalk.blue('📝 Admin action logged:', action));
  } catch (error) {
    console.warn(chalk.yellow('⚠️ Failed to log admin action:'), error.message);
  }
}

// Check if content exists
async function contentExists(collection, id) {
  try {
    const db = getFirestore();
    const doc = await db.collection(collection).doc(id).get();
    return doc.exists;
  } catch (error) {
    return false;
  }
}

// Get current version
async function getCurrentVersion() {
  try {
    const db = getFirestore();
    const versionDoc = await db.collection('global_config').doc('version').get();
    return versionDoc.exists ? versionDoc.data().version || 1 : 1;
  } catch (error) {
    return 1;
  }
}

// Update version
async function updateVersion(newVersion) {
  try {
    const db = getFirestore();
    await db.collection('global_config').doc('version').set({
      version: newVersion,
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      updatedBy: 'admin-script'
    }, { merge: true });
    return newVersion;
  } catch (error) {
    throw new Error(`Failed to update version: ${error.message}`);
  }
}

module.exports = {
  initializeAdmin,
  getFirestore,
  generateId,
  validateRequired,
  logAdminAction,
  contentExists,
  getCurrentVersion,
  updateVersion,
  admin
};

