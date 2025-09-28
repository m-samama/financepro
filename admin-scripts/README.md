# ProsperPro Admin Scripts

Firebase Admin SDK scripts for managing ProsperPro content and user assignments.

## Setup

1. Install dependencies:
```bash
npm install
```

2. Set up Firebase credentials:
```bash
# Option 1: Service Account Key
export GOOGLE_APPLICATION_CREDENTIALS="/path/to/service-account-key.json"

# Option 2: Default credentials (for local development)
gcloud auth application-default login
```

3. Set project ID:
```bash
export GCLOUD_PROJECT="finance-tracker-pro1"
```

## Usage

### Create Content

#### Create a Reward
```bash
npm run create-reward -- --name "Welcome Bonus" --description "Get started with ProsperPro" --points 100 --icon "gift" --category "onboarding"
```

#### Create an Achievement
```bash
npm run create-achievement -- --name "First Goal" --description "Set your first financial goal" --points 50 --icon "target" --category "goals"
```

#### Create an Activity
```bash
npm run create-activity -- --name "Financial Literacy" --description "Learn about personal finance" --points 25 --icon "book" --type "education" --url "https://example.com/learn"
```

### Bulk Operations

#### Bulk Assign Rewards
```bash
# From comma-separated list
npm run bulk-assign -- --reward "reward_123" --users "user1,user2,user3" --type "manual"

# From JSON file
npm run bulk-assign -- --reward "reward_123" --users "users.json" --type "welcome_gift"
```

#### List Content
```bash
# List all content
npm run list-content

# List only rewards
npm run list-content -- --type rewards

# List with custom limit
npm run list-content -- --type achievements --limit 20
```

#### Update Version
```bash
# Auto-increment version
npm run update-version -- --auto

# Set specific version
npm run update-version -- --version 5
```

### Dry Run Mode

Add `--dry-run` to any command to preview changes without executing them:

```bash
npm run create-reward -- --name "Test Reward" --description "Test" --dry-run
```

## Examples

### Create Welcome Gift System
```bash
# 1. Create welcome reward
npm run create-reward -- --name "Welcome Gift" --description "Welcome to ProsperPro!" --points 100 --icon "gift" --category "onboarding"

# 2. Create welcome achievement
npm run create-achievement -- --name "Welcome Achievement" --description "Complete your profile setup" --points 50 --icon "star" --category "onboarding"

# 3. Create welcome activity
npm run create-activity -- --name "Welcome Activity" --description "Get started with ProsperPro" --points 25 --icon "rocket" --type "onboarding"

# 4. Update version to invalidate cache
npm run update-version -- --auto
```

### Bulk Assign Welcome Gifts
```bash
# Create users.json file with user IDs
echo '["user1", "user2", "user3"]' > users.json

# Bulk assign welcome reward
npm run bulk-assign -- --reward "welcome_reward_123" --users "users.json" --type "welcome_gift"
```

## Security

- All operations are logged to `/admin_logs` collection
- Admin privileges are required for write operations
- Idempotent operations prevent duplicate assignments
- Version tracking ensures cache invalidation

## Error Handling

- Comprehensive error messages with suggestions
- Dry run mode for safe testing
- Validation of all input parameters
- Rollback capabilities for failed operations

## Monitoring

- All operations generate correlation IDs for tracking
- Admin actions are logged with timestamps and details
- Performance metrics are collected automatically
- Failed operations are logged with error details

