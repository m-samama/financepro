const { getFirestore } = require('../lib/firebase-admin');
const chalk = require('chalk');

async function listContent(options) {
  const { type, status, limit } = options;
  const limitValue = parseInt(limit) || 50;

  const db = getFirestore();
  const results = {};

  try {
    // List rewards
    if (type === 'all' || type === 'rewards') {
      console.log(chalk.blue('🎁 Fetching rewards...'));
      const rewardsSnapshot = await db.collection('global/rewards')
        .where('status', '==', status)
        .limit(limitValue)
        .get();

      results.rewards = rewardsSnapshot.docs.map(doc => ({
        id: doc.id,
        ...doc.data()
      }));

      console.log(chalk.green(`✅ Found ${results.rewards.length} rewards`));
    }

    // List achievements
    if (type === 'all' || type === 'achievements') {
      console.log(chalk.blue('🏆 Fetching achievements...'));
      const achievementsSnapshot = await db.collection('global/achievements')
        .where('status', '==', status)
        .limit(limitValue)
        .get();

      results.achievements = achievementsSnapshot.docs.map(doc => ({
        id: doc.id,
        ...doc.data()
      }));

      console.log(chalk.green(`✅ Found ${results.achievements.length} achievements`));
    }

    // List activities
    if (type === 'all' || type === 'activities') {
      console.log(chalk.blue('🎯 Fetching activities...'));
      const activitiesSnapshot = await db.collection('global/activities')
        .where('status', '==', status)
        .limit(limitValue)
        .get();

      results.activities = activitiesSnapshot.docs.map(doc => ({
        id: doc.id,
        ...doc.data()
      }));

      console.log(chalk.green(`✅ Found ${results.activities.length} activities`));
    }

    // Display results
    console.log(chalk.blue('\n📋 Content Summary:'));
    
    if (results.rewards) {
      console.log(chalk.blue('\n🎁 Rewards:'));
      results.rewards.forEach(reward => {
        console.log(`  ${chalk.blue('ID:')} ${reward.id}`);
        console.log(`  ${chalk.blue('Name:')} ${reward.name}`);
        console.log(`  ${chalk.blue('Points:')} ${reward.points}`);
        console.log(`  ${chalk.blue('Category:')} ${reward.category}`);
        console.log(`  ${chalk.blue('Created:')} ${reward.createdAt}`);
        console.log('  ---');
      });
    }

    if (results.achievements) {
      console.log(chalk.blue('\n🏆 Achievements:'));
      results.achievements.forEach(achievement => {
        console.log(`  ${chalk.blue('ID:')} ${achievement.id}`);
        console.log(`  ${chalk.blue('Name:')} ${achievement.name}`);
        console.log(`  ${chalk.blue('Points:')} ${achievement.points}`);
        console.log(`  ${chalk.blue('Category:')} ${achievement.category}`);
        console.log(`  ${chalk.blue('Created:')} ${achievement.createdAt}`);
        console.log('  ---');
      });
    }

    if (results.activities) {
      console.log(chalk.blue('\n🎯 Activities:'));
      results.activities.forEach(activity => {
        console.log(`  ${chalk.blue('ID:')} ${activity.id}`);
        console.log(`  ${chalk.blue('Name:')} ${activity.name}`);
        console.log(`  ${chalk.blue('Points:')} ${activity.points}`);
        console.log(`  ${chalk.blue('Type:')} ${activity.type}`);
        console.log(`  ${chalk.blue('Premium:')} ${activity.requiresPremium ? 'Yes' : 'No'}`);
        console.log(`  ${chalk.blue('Created:')} ${activity.createdAt}`);
        console.log('  ---');
      });
    }

    return results;

  } catch (error) {
    console.error(chalk.red('❌ Failed to fetch content:'), error.message);
    throw error;
  }
}

module.exports = listContent;

