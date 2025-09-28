#!/usr/bin/env node

const { Command } = require('commander');
const chalk = require('chalk');
const ora = require('ora');

// Import script modules
const createReward = require('./scripts/create-reward');
const createAchievement = require('./scripts/create-achievement');
const createActivity = require('./scripts/create-activity');
const bulkAssign = require('./scripts/bulk-assign');
const listContent = require('./scripts/list-content');
const updateVersion = require('./scripts/update-version');

const program = new Command();

program
  .name('prosperpro-admin')
  .description('ProsperPro Firebase Admin SDK Content Management Tools')
  .version('1.0.0');

// Create reward command
program
  .command('create-reward')
  .description('Create a new global reward')
  .option('-n, --name <name>', 'Reward name')
  .option('-d, --description <description>', 'Reward description')
  .option('-p, --points <points>', 'Points value', '100')
  .option('-i, --icon <icon>', 'Icon name', 'gift')
  .option('-c, --category <category>', 'Reward category', 'general')
  .option('-e, --expires <expires>', 'Expiration date (ISO string)')
  .option('--dry-run', 'Preview without creating')
  .action(async (options) => {
    const spinner = ora('Creating reward...').start();
    try {
      const result = await createReward(options);
      spinner.succeed(chalk.green('Reward created successfully!'));
      console.log(chalk.blue('Reward ID:'), result.id);
    } catch (error) {
      spinner.fail(chalk.red('Failed to create reward:'), error.message);
      process.exit(1);
    }
  });

// Create achievement command
program
  .command('create-achievement')
  .description('Create a new global achievement')
  .option('-n, --name <name>', 'Achievement name')
  .option('-d, --description <description>', 'Achievement description')
  .option('-p, --points <points>', 'Points value', '50')
  .option('-i, --icon <icon>', 'Icon name', 'star')
  .option('-c, --category <category>', 'Achievement category', 'general')
  .option('-r, --requirements <requirements>', 'Requirements JSON string')
  .option('--dry-run', 'Preview without creating')
  .action(async (options) => {
    const spinner = ora('Creating achievement...').start();
    try {
      const result = await createAchievement(options);
      spinner.succeed(chalk.green('Achievement created successfully!'));
      console.log(chalk.blue('Achievement ID:'), result.id);
    } catch (error) {
      spinner.fail(chalk.red('Failed to create achievement:'), error.message);
      process.exit(1);
    }
  });

// Create activity command
program
  .command('create-activity')
  .description('Create a new global activity')
  .option('-n, --name <name>', 'Activity name')
  .option('-d, --description <description>', 'Activity description')
  .option('-p, --points <points>', 'Points value', '25')
  .option('-i, --icon <icon>', 'Icon name', 'activity')
  .option('-t, --type <type>', 'Activity type', 'bonus')
  .option('-u, --url <url>', 'Activity URL')
  .option('--premium', 'Requires premium access')
  .option('--dry-run', 'Preview without creating')
  .action(async (options) => {
    const spinner = ora('Creating activity...').start();
    try {
      const result = await createActivity(options);
      spinner.succeed(chalk.green('Activity created successfully!'));
      console.log(chalk.blue('Activity ID:'), result.id);
    } catch (error) {
      spinner.fail(chalk.red('Failed to create activity:'), error.message);
      process.exit(1);
    }
  });

// Bulk assign command
program
  .command('bulk-assign')
  .description('Bulk assign rewards to users')
  .option('-r, --reward <rewardId>', 'Reward ID to assign')
  .option('-u, --users <users>', 'Comma-separated user IDs or file path')
  .option('-t, --type <type>', 'Assignment type', 'manual')
  .option('-e, --expires <expires>', 'Expiration date (ISO string)')
  .option('--dry-run', 'Preview without assigning')
  .action(async (options) => {
    const spinner = ora('Bulk assigning rewards...').start();
    try {
      const result = await bulkAssign(options);
      spinner.succeed(chalk.green('Bulk assignment completed!'));
      console.log(chalk.blue('Assignments created:'), result.assignmentsCreated);
      console.log(chalk.yellow('Duplicates found:'), result.duplicatesFound);
    } catch (error) {
      spinner.fail(chalk.red('Failed to bulk assign:'), error.message);
      process.exit(1);
    }
  });

// List content command
program
  .command('list-content')
  .description('List all global content')
  .option('-t, --type <type>', 'Content type (rewards, achievements, activities)', 'all')
  .option('-s, --status <status>', 'Filter by status', 'active')
  .option('-l, --limit <limit>', 'Limit results', '50')
  .action(async (options) => {
    const spinner = ora('Fetching content...').start();
    try {
      const result = await listContent(options);
      spinner.succeed(chalk.green('Content fetched successfully!'));
      console.log(result);
    } catch (error) {
      spinner.fail(chalk.red('Failed to fetch content:'), error.message);
      process.exit(1);
    }
  });

// Update version command
program
  .command('update-version')
  .description('Update global content version for cache invalidation')
  .option('-v, --version <version>', 'New version number')
  .option('--auto', 'Auto-increment version')
  .action(async (options) => {
    const spinner = ora('Updating version...').start();
    try {
      const result = await updateVersion(options);
      spinner.succeed(chalk.green('Version updated successfully!'));
      console.log(chalk.blue('New version:'), result.version);
    } catch (error) {
      spinner.fail(chalk.red('Failed to update version:'), error.message);
      process.exit(1);
    }
  });

// Error handling
program.on('command:*', () => {
  console.error(chalk.red('Invalid command. Use --help for available commands.'));
  process.exit(1);
});

// Parse command line arguments
program.parse();

// Show help if no command provided
if (!process.argv.slice(2).length) {
  program.outputHelp();
}

