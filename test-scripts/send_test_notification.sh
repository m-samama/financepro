#!/bin/bash
# Script to request a test notification from App Store Server API
# Documentation: https://developer.apple.com/documentation/appstoreserverapi/request-a-test-notification

set -e

echo "🧪 App Store Server API - Request Test Notification"
echo "=================================================="
echo ""

# Configuration
ISSUER_ID="YOUR_ISSUER_ID"  # Get from App Store Connect → Users and Access → Keys
KEY_ID="YOUR_KEY_ID"        # Your App Store Connect API Key ID
TEAM_ID="YOUR_TEAM_ID"      # Your Apple Developer Team ID
KEY_FILE="AuthKey_${KEY_ID}.p8"  # Your downloaded .p8 key file path

# Check if key file exists
if [ ! -f "$KEY_FILE" ]; then
    echo "❌ Error: Key file not found: $KEY_FILE"
    echo ""
    echo "To get your API key:"
    echo "1. Go to: https://appstoreconnect.apple.com/access/api"
    echo "2. Click 'Keys' tab under 'App Store Connect API'"
    echo "3. Click '+' to generate a new key (if you don't have one)"
    echo "4. Role: App Manager or Admin"
    echo "5. Download the .p8 key file"
    echo "6. Save it as: $KEY_FILE (in this directory)"
    echo ""
    echo "Then update this script with:"
    echo "  ISSUER_ID (from API Keys page)"
    echo "  KEY_ID (from the key name)"
    echo "  TEAM_ID (from Membership page)"
    exit 1
fi

echo "📝 Generating JWT token..."

# Get current timestamp
NOW=$(date +%s)
EXP=$((NOW + 1200))  # Expires in 20 minutes

# Create JWT header
HEADER=$(echo -n '{"alg":"ES256","kid":"'$KEY_ID'","typ":"JWT"}' | openssl base64 -e -A | tr '+/' '-_' | tr -d '=')

# Create JWT payload
PAYLOAD=$(echo -n '{"iss":"'$ISSUER_ID'","iat":'$NOW',"exp":'$EXP',"aud":"appstoreconnect-v1"}' | openssl base64 -e -A | tr '+/' '-_' | tr -d '=')

# Sign the token
UNSIGNED_TOKEN="$HEADER.$PAYLOAD"
SIGNATURE=$(echo -n "$UNSIGNED_TOKEN" | openssl dgst -sha256 -sign "$KEY_FILE" | openssl base64 -e -A | tr '+/' '-_' | tr -d '=')
JWT="$UNSIGNED_TOKEN.$SIGNATURE"

echo "✅ JWT token generated"
echo ""

# Make API request
echo "📤 Sending test notification request to Apple..."
echo ""

RESPONSE=$(curl -s -w "\nHTTP_STATUS:%{http_code}" -X POST \
  "https://api.storekit.itunes.apple.com/inApps/v1/notifications/test" \
  -H "Authorization: Bearer $JWT" \
  -H "Content-Type: application/json")

# Extract HTTP status
HTTP_STATUS=$(echo "$RESPONSE" | grep "HTTP_STATUS" | cut -d: -f2)
BODY=$(echo "$RESPONSE" | sed '/HTTP_STATUS/d')

echo "Response Status: $HTTP_STATUS"
echo "Response Body: $BODY"
echo ""

if [ "$HTTP_STATUS" = "200" ] || [ "$HTTP_STATUS" = "204" ]; then
    echo "✅ Success! Test notification sent."
    echo ""
    echo "🔍 Check your webhook logs:"
    echo "   Firebase Console → Functions → Logs → appStoreWebhook"
    echo ""
    echo "   OR run: firebase functions:log --only appStoreWebhook"
    echo ""
    echo "You should see a log entry within 30 seconds."
else
    echo "❌ Request failed with status $HTTP_STATUS"
    echo ""
    echo "Common issues:"
    echo "  - 401: Check your JWT credentials (ISSUER_ID, KEY_ID, TEAM_ID)"
    echo "  - 403: Key doesn't have proper permissions (needs App Manager role)"
    echo "  - 404: Check API endpoint URL"
fi

