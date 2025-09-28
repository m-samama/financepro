const { getFirestore, generateId, validateRequired, logAdminAction, contentExists, updateVersion } = require('../lib/firebase-admin');
const chalk = require('chalk');

async function createReward(options) {
  const { name, description, points, icon, category, expires, dryRun } = options;

  // Validate required fields
  validateRequired(['name', 'description'], { name, description });

  // Parse points
  const pointsValue = parseInt(points) || 100;
  if (pointsValue < 0) {
    throw new Error('Points must be a positive number');
  }

  // Generate reward ID
  const rewardId = generateId('reward');

  // Check if reward with same name exists
  const db = getFirestore();
  const existingRewards = await db.collection('global/rewards')
    .where('name', '==', name)
    .where('status', '==', 'active')
    .get();

  if (!existingRewards.empty) {
    throw new Error(`Reward with name "${name}" already exists`);
  }

  // Prepare reward data
  const rewardData = {
    id: rewardId,
    name: name.trim(),
    description: description.trim(),
    points: pointsValue,
    icon: icon || 'gift',
    category: category || 'general',
    status: 'active',
    version: 1,
    createdAt: new Date().toISOString(),
    createdBy: 'admin-script',
    metadata: {
      source: 'admin-script',
      dryRun: dryRun || false
    }
  };

  // Add expiration if provided
  if (expires) {
    const expirationDate = new Date(expires);
    if (isNaN(expirationDate.getTime())) {
      throw new Error('Invalid expiration date format. Use ISO string (e.g., 2024-12-31T23:59:59Z)');
    }
    rewardData.expiresAt = expirationDate.toISOString();
  }

  // Dry run preview
  if (dryRun) {
    console.log(chalk.yellow('🔍 DRY RUN - Preview:'));
    console.log(chalk.blue('Reward ID:'), rewardId);
    console.log(chalk.blue('Name:'), rewardData.name);
    console.log(chalk.blue('Description:'), rewardData.description);
    console.log(chalk.blue('Points:'), rewardData.points);
    console.log(chalk.blue('Icon:'), rewardData.icon);
    console.log(chalk.blue('Category:'), rewardData.category);
    if (rewardData.expiresAt) {
      console.log(chalk.blue('Expires:'), rewardData.expiresAt);
    }
    return { id: rewardId, dryRun: true };
  }

  // Create reward in Firestore
  await db.collection('global/rewards').doc(rewardId).set(rewardData);

  // Update global version for cache invalidation
  const currentVersion = await getCurrentVersion();
  await updateVersion(currentVersion + 1);

  // Log admin action
  await logAdminAction('admin-script', 'create_reward', 'global/rewards', {
    rewardId,
    name: rewardData.name,
    points: rewardData.points,
    category: rewardData.category,
    success: true
  });

  console.log(chalk.green('✅ Reward created successfully!'));
  console.log(chalk.blue('Reward ID:'), rewardId);
  console.log(chalk.blue('Name:'), rewardData.name);
  console.log(chalk.blue('Points:'), rewardData.points);
  console.log(chalk.blue('Category:'), rewardData.category);

  return { id: rewardId, ...rewardData };
}

module.exports = createReward;

