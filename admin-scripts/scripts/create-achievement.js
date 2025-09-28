const { getFirestore, generateId, validateRequired, logAdminAction, updateVersion } = require('../lib/firebase-admin');
const chalk = require('chalk');

async function createAchievement(options) {
  const { name, description, points, icon, category, requirements, dryRun } = options;

  // Validate required fields
  validateRequired(['name', 'description'], { name, description });

  // Parse points
  const pointsValue = parseInt(points) || 50;
  if (pointsValue < 0) {
    throw new Error('Points must be a positive number');
  }

  // Parse requirements if provided
  let requirementsData = null;
  if (requirements) {
    try {
      requirementsData = JSON.parse(requirements);
    } catch (error) {
      throw new Error('Invalid requirements JSON format');
    }
  }

  // Generate achievement ID
  const achievementId = generateId('achievement');

  // Check if achievement with same name exists
  const db = getFirestore();
  const existingAchievements = await db.collection('global/achievements')
    .where('name', '==', name)
    .where('status', '==', 'active')
    .get();

  if (!existingAchievements.empty) {
    throw new Error(`Achievement with name "${name}" already exists`);
  }

  // Prepare achievement data
  const achievementData = {
    id: achievementId,
    name: name.trim(),
    description: description.trim(),
    points: pointsValue,
    icon: icon || 'star',
    category: category || 'general',
    status: 'active',
    version: 1,
    createdAt: new Date().toISOString(),
    createdBy: 'admin-script',
    requirements: requirementsData || {
      type: 'manual',
      description: 'Complete the required actions'
    },
    metadata: {
      source: 'admin-script',
      dryRun: dryRun || false
    }
  };

  // Dry run preview
  if (dryRun) {
    console.log(chalk.yellow('🔍 DRY RUN - Preview:'));
    console.log(chalk.blue('Achievement ID:'), achievementId);
    console.log(chalk.blue('Name:'), achievementData.name);
    console.log(chalk.blue('Description:'), achievementData.description);
    console.log(chalk.blue('Points:'), achievementData.points);
    console.log(chalk.blue('Icon:'), achievementData.icon);
    console.log(chalk.blue('Category:'), achievementData.category);
    console.log(chalk.blue('Requirements:'), JSON.stringify(achievementData.requirements, null, 2));
    return { id: achievementId, dryRun: true };
  }

  // Create achievement in Firestore
  await db.collection('global/achievements').doc(achievementId).set(achievementData);

  // Update global version for cache invalidation
  const currentVersion = await getCurrentVersion();
  await updateVersion(currentVersion + 1);

  // Log admin action
  await logAdminAction('admin-script', 'create_achievement', 'global/achievements', {
    achievementId,
    name: achievementData.name,
    points: achievementData.points,
    category: achievementData.category,
    success: true
  });

  console.log(chalk.green('✅ Achievement created successfully!'));
  console.log(chalk.blue('Achievement ID:'), achievementId);
  console.log(chalk.blue('Name:'), achievementData.name);
  console.log(chalk.blue('Points:'), achievementData.points);
  console.log(chalk.blue('Category:'), achievementData.category);

  return { id: achievementId, ...achievementData };
}

module.exports = createAchievement;

