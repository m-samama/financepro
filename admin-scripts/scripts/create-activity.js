const { getFirestore, generateId, validateRequired, logAdminAction, updateVersion } = require('../lib/firebase-admin');
const chalk = require('chalk');

async function createActivity(options) {
  const { name, description, points, icon, type, url, premium, dryRun } = options;

  // Validate required fields
  validateRequired(['name', 'description'], { name, description });

  // Parse points
  const pointsValue = parseInt(points) || 25;
  if (pointsValue < 0) {
    throw new Error('Points must be a positive number');
  }

  // Validate URL if provided
  if (url && !isValidUrl(url)) {
    throw new Error('Invalid URL format');
  }

  // Generate activity ID
  const activityId = generateId('activity');

  // Check if activity with same name exists
  const db = getFirestore();
  const existingActivities = await db.collection('global/activities')
    .where('name', '==', name)
    .where('status', '==', 'active')
    .get();

  if (!existingActivities.empty) {
    throw new Error(`Activity with name "${name}" already exists`);
  }

  // Prepare activity data
  const activityData = {
    id: activityId,
    name: name.trim(),
    description: description.trim(),
    points: pointsValue,
    icon: icon || 'activity',
    type: type || 'bonus',
    status: 'active',
    version: 1,
    createdAt: new Date().toISOString(),
    createdBy: 'admin-script',
    requiresPremium: premium || false,
    url: url || null,
    metadata: {
      source: 'admin-script',
      dryRun: dryRun || false
    }
  };

  // Dry run preview
  if (dryRun) {
    console.log(chalk.yellow('🔍 DRY RUN - Preview:'));
    console.log(chalk.blue('Activity ID:'), activityId);
    console.log(chalk.blue('Name:'), activityData.name);
    console.log(chalk.blue('Description:'), activityData.description);
    console.log(chalk.blue('Points:'), activityData.points);
    console.log(chalk.blue('Icon:'), activityData.icon);
    console.log(chalk.blue('Type:'), activityData.type);
    console.log(chalk.blue('Requires Premium:'), activityData.requiresPremium);
    if (activityData.url) {
      console.log(chalk.blue('URL:'), activityData.url);
    }
    return { id: activityId, dryRun: true };
  }

  // Create activity in Firestore
  await db.collection('global/activities').doc(activityId).set(activityData);

  // Update global version for cache invalidation
  const currentVersion = await getCurrentVersion();
  await updateVersion(currentVersion + 1);

  // Log admin action
  await logAdminAction('admin-script', 'create_activity', 'global/activities', {
    activityId,
    name: activityData.name,
    points: activityData.points,
    type: activityData.type,
    requiresPremium: activityData.requiresPremium,
    success: true
  });

  console.log(chalk.green('✅ Activity created successfully!'));
  console.log(chalk.blue('Activity ID:'), activityId);
  console.log(chalk.blue('Name:'), activityData.name);
  console.log(chalk.blue('Points:'), activityData.points);
  console.log(chalk.blue('Type:'), activityData.type);
  console.log(chalk.blue('Requires Premium:'), activityData.requiresPremium);

  return { id: activityId, ...activityData };
}

// Helper function to validate URL
function isValidUrl(string) {
  try {
    new URL(string);
    return true;
  } catch (_) {
    return false;
  }
}

module.exports = createActivity;

