const { getFirestore, generateId, logAdminAction } = require('../lib/firebase-admin');
const chalk = require('chalk');
const fs = require('fs');

async function bulkAssign(options) {
  const { reward, users, type, expires, dryRun } = options;

  // Validate required fields
  if (!reward) {
    throw new Error('Reward ID is required');
  }

  if (!users) {
    throw new Error('Users list is required');
  }

  // Parse users list
  let userIds = [];
  if (users.startsWith('[') || users.includes(',')) {
    // Comma-separated list or JSON array
    try {
      userIds = JSON.parse(users);
    } catch {
      userIds = users.split(',').map(id => id.trim());
    }
  } else if (fs.existsSync(users)) {
    // File path
    try {
      const fileContent = fs.readFileSync(users, 'utf8');
      userIds = JSON.parse(fileContent);
    } catch (error) {
      throw new Error(`Failed to read users file: ${error.message}`);
    }
  } else {
    throw new Error('Invalid users format. Provide comma-separated IDs, JSON array, or file path');
  }

  if (!Array.isArray(userIds) || userIds.length === 0) {
    throw new Error('No valid user IDs provided');
  }

  // Limit batch size
  const MAX_BATCH_SIZE = 500;
  if (userIds.length > MAX_BATCH_SIZE) {
    throw new Error(`Too many users. Maximum ${MAX_BATCH_SIZE} users per batch.`);
  }

  // Validate expiration date if provided
  let expirationDate = null;
  if (expires) {
    expirationDate = new Date(expires);
    if (isNaN(expirationDate.getTime())) {
      throw new Error('Invalid expiration date format. Use ISO string (e.g., 2024-12-31T23:59:59Z)');
    }
  }

  const db = getFirestore();
  const correlationId = generateId('bulk_assign');
  const assignments = [];
  const duplicates = [];
  const errors = [];

  console.log(chalk.blue('📋 Bulk Assignment Details:'));
  console.log(chalk.blue('Reward ID:'), reward);
  console.log(chalk.blue('User Count:'), userIds.length);
  console.log(chalk.blue('Assignment Type:'), type || 'manual');
  if (expirationDate) {
    console.log(chalk.blue('Expires:'), expirationDate.toISOString());
  }
  console.log(chalk.blue('Correlation ID:'), correlationId);

  if (dryRun) {
    console.log(chalk.yellow('🔍 DRY RUN - No assignments will be created'));
    return {
      totalUsers: userIds.length,
      assignmentsCreated: 0,
      duplicatesFound: 0,
      errors: 0,
      dryRun: true
    };
  }

  // Process in chunks to avoid batch write limits
  const chunks = [];
  for (let i = 0; i < userIds.length; i += 500) {
    chunks.push(userIds.slice(i, i + 500));
  }

  console.log(chalk.blue('📦 Processing'), chunks.length, 'chunks...');

  for (let chunkIndex = 0; chunkIndex < chunks.length; chunkIndex++) {
    const chunk = chunks[chunkIndex];
    console.log(chalk.blue(`Processing chunk ${chunkIndex + 1}/${chunks.length} (${chunk.length} users)...`));

    const chunkBatch = db.batch();

    for (const userId of chunk) {
      try {
        // Create idempotent assignment ID
        const assignmentId = `${userId}_${reward}_${type || 'manual'}_${Date.now()}`;
        const assignmentRef = db.collection('assignments').doc(assignmentId);

        // Check for existing assignment (idempotency check)
        const existingAssignment = await assignmentRef.get();
        if (existingAssignment.exists) {
          duplicates.push({ userId, assignmentId: existingAssignment.id });
          continue;
        }

        // Create assignment document
        const assignment = {
          userId,
          rewardId: reward,
          assignmentType: type || 'manual',
          status: 'active',
          assignedAt: new Date().toISOString(),
          assignedBy: 'admin-script',
          expiresAt: expirationDate ? expirationDate.toISOString() : null,
          metadata: {
            correlationId,
            batchId: correlationId,
            source: 'admin-script'
          },
          version: 1
        };

        chunkBatch.set(assignmentRef, assignment);
        assignments.push({ userId, assignmentId });

      } catch (error) {
        errors.push({ userId, error: error.message });
      }
    }

    // Commit chunk batch
    await chunkBatch.commit();
    console.log(chalk.green(`✅ Chunk ${chunkIndex + 1} completed`));
  }

  // Log admin action
  await logAdminAction('admin-script', 'bulk_assign_rewards', 'assignments', {
    rewardId: reward,
    userIdCount: userIds.length,
    assignmentsCreated: assignments.length,
    duplicatesFound: duplicates.length,
    errors: errors.length,
    correlationId,
    success: errors.length === 0
  });

  console.log(chalk.green('✅ Bulk assignment completed!'));
  console.log(chalk.blue('Total Users:'), userIds.length);
  console.log(chalk.green('Assignments Created:'), assignments.length);
  console.log(chalk.yellow('Duplicates Found:'), duplicates.length);
  if (errors.length > 0) {
    console.log(chalk.red('Errors:'), errors.length);
    console.log(chalk.red('Error Details:'), errors.slice(0, 5)); // Show first 5 errors
  }

  return {
    totalUsers: userIds.length,
    assignmentsCreated: assignments.length,
    duplicatesFound: duplicates.length,
    errors: errors.length,
    assignments: assignments.slice(0, 10), // Return first 10 for verification
    correlationId
  };
}

module.exports = bulkAssign;

