const { getCurrentVersion, updateVersion, logAdminAction } = require('../lib/firebase-admin');
const chalk = require('chalk');

async function updateVersionScript(options) {
  const { version, auto } = options;

  try {
    const currentVersion = await getCurrentVersion();
    console.log(chalk.blue('Current version:'), currentVersion);

    let newVersion;
    if (auto) {
      newVersion = currentVersion + 1;
    } else if (version) {
      newVersion = parseInt(version);
      if (isNaN(newVersion) || newVersion <= 0) {
        throw new Error('Version must be a positive integer');
      }
      if (newVersion <= currentVersion) {
        throw new Error(`New version (${newVersion}) must be greater than current version (${currentVersion})`);
      }
    } else {
      throw new Error('Either --version or --auto flag is required');
    }

    console.log(chalk.blue('Updating to version:'), newVersion);

    // Update version
    await updateVersion(newVersion);

    // Log admin action
    await logAdminAction('admin-script', 'update_version', 'global_config', {
      oldVersion: currentVersion,
      newVersion: newVersion,
      success: true
    });

    console.log(chalk.green('✅ Version updated successfully!'));
    console.log(chalk.blue('Previous version:'), currentVersion);
    console.log(chalk.blue('New version:'), newVersion);

    return { version: newVersion, previousVersion: currentVersion };

  } catch (error) {
    console.error(chalk.red('❌ Failed to update version:'), error.message);
    throw error;
  }
}

module.exports = updateVersionScript;

